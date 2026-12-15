import Foundation

/// Sanitized metadata hints extracted from safe Docker container labels.
public struct DockerLabelHints: Equatable, Sendable {
    public let displayTitle: String?
    public let description: String?
    public let category: NASServiceCategory?
    public let iconHint: String?
    public let webUIHint: String?
    public let explicitVisibility: Bool?
    public let stackName: String?

    public init(
        displayTitle: String? = nil,
        description: String? = nil,
        category: NASServiceCategory? = nil,
        iconHint: String? = nil,
        webUIHint: String? = nil,
        explicitVisibility: Bool? = nil,
        stackName: String? = nil
    ) {
        self.displayTitle = displayTitle
        self.description = description
        self.category = category
        self.iconHint = iconHint
        self.webUIHint = webUIHint
        self.explicitVisibility = explicitVisibility
        self.stackName = stackName
    }

    public var isEmpty: Bool {
        displayTitle == nil
            && description == nil
            && category == nil
            && iconHint == nil
            && webUIHint == nil
            && explicitVisibility == nil
            && stackName == nil
    }
}

/// Result of a bounded, read-only HTTP Web UI sniff against a candidate service endpoint.
public struct WebUIProbeResult: Equatable, Sendable {
    public let finalURL: URL
    public let statusCode: Int
    public let isWebUI: Bool
    public let pageTitle: String?
    public let inferredCategory: NASServiceCategory?

    public init(
        finalURL: URL,
        statusCode: Int,
        isWebUI: Bool,
        pageTitle: String? = nil,
        inferredCategory: NASServiceCategory? = nil
    ) {
        self.finalURL = finalURL
        self.statusCode = statusCode
        self.isWebUI = isWebUI
        self.pageTitle = pageTitle
        self.inferredCategory = inferredCategory
    }
}

/// Read-only Docker label parser, bounded Web UI sniffer, and privacy-safe fingerprint formatter
/// shared across iOS, iPadOS, and tvOS.
public enum ServiceWebUIProber {
    public struct HTTPResponseSnapshot: Sendable {
        public let statusCode: Int
        public let contentType: String?
        public let finalURL: URL?
        public let bodyPrefix: Data

        public init(
            statusCode: Int,
            contentType: String?,
            finalURL: URL?,
            bodyPrefix: Data
        ) {
            self.statusCode = statusCode
            self.contentType = contentType
            self.finalURL = finalURL
            self.bodyPrefix = bodyPrefix
        }
    }

    public typealias ProbeTransport = @Sendable (URLRequest) async throws -> HTTPResponseSnapshot

    public static let allowedDockerLabelPrefixes: [String] = [
        "nastart.",
        "homepage.",
        "org.opencontainers.image.",
        "net.unraid.docker.",
        "com.docker.compose.",
        "io.portainer.",
    ]

    public static let maxSniffBodyBytes = 32 * 1024

    private static let infrastructureImages: Set<String> = [
        "postgres", "postgresql", "postgis", "timescaledb", "mariadb", "mysql", "percona",
        "redis", "valkey", "keydb", "memcached", "mongo", "mongodb",
        "rabbitmq", "kafka", "zookeeper", "mosquitto", "eclipse-mosquitto",
        "elasticsearch", "opensearch", "clickhouse", "influxdb",
        "watchtower", "diun", "docker-socket-proxy", "socket-proxy", "dind",
        "cloudflared", "gluetun", "wireguard", "coturn", "unbound",
        "coredns", "etcd", "pause", "busybox", "alpine", "debian", "ubuntu", "scratch",
        "promtail", "fluentd", "fluent-bit", "vector",
        "nastart-agent", "nastart-agent-proxy", "nastart-agent-discovery",
    ]

    private static let unhelpfulHTMLTitles: Set<String> = [
        "400 bad request", "401 unauthorized", "403 forbidden", "404 not found",
        "500 internal server error", "502 bad gateway", "503 service unavailable",
        "504 gateway time-out", "504 gateway timeout", "error", "untitled",
        "welcome to nginx!", "apache2 ubuntu default page",
    ]

    /// Filters internal service-discovery hints. These values are not shareable diagnostics.
    public static func sanitizeDockerLabels(_ raw: [String: String]) -> [String: String] {
        var sanitized: [String: String] = [:]
        for (key, value) in raw {
            let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard allowedDockerLabelPrefixes.contains(where: { trimmedKey.hasPrefix($0) }) else {
                continue
            }
            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedValue.isEmpty else { continue }
            if trimmedKey.hasSuffix(".url") || trimmedKey.hasSuffix(".href") || trimmedKey.hasSuffix(".webui") {
                if let safeURL = sanitizeWebHintURL(trimmedValue) {
                    sanitized[trimmedKey] = safeURL
                }
            } else {
                sanitized[trimmedKey] = String(trimmedValue.prefix(160))
            }
        }
        return sanitized
    }

    public static func parseDockerLabels(_ raw: [String: String]) -> DockerLabelHints {
        let labels = sanitizeDockerLabels(raw)
        let displayTitle = firstNonEmpty(labels, keys: [
            "nastart.name",
            "nastart.title",
            "homepage.name",
            "net.unraid.docker.webui.title",
            "org.opencontainers.image.title",
        ])
        let description = firstNonEmpty(labels, keys: [
            "nastart.description",
            "homepage.description",
            "org.opencontainers.image.description",
        ])
        let iconHint = firstNonEmpty(labels, keys: [
            "nastart.icon",
            "homepage.icon",
            "net.unraid.docker.icon",
        ])
        let webUIHint = firstNonEmpty(labels, keys: [
            "nastart.url",
            "nastart.path",
            "homepage.href",
            "net.unraid.docker.webui",
        ])
        let stackName = firstNonEmpty(labels, keys: [
            "com.docker.compose.project",
            "io.portainer.stack.name",
        ])
        let category = parseCategoryHint(
            firstNonEmpty(labels, keys: ["nastart.category", "homepage.group"])
        )

        let explicitVisibility: Bool?
        if let rawHidden = firstNonEmpty(labels, keys: ["nastart.hidden"])?.lowercased() {
            if ["1", "true", "yes"].contains(rawHidden) {
                explicitVisibility = false
            } else if ["0", "false", "no"].contains(rawHidden) {
                explicitVisibility = true
            } else {
                explicitVisibility = nil
            }
        } else if let rawVisible = firstNonEmpty(labels, keys: ["nastart.visible"])?.lowercased() {
            if ["1", "true", "yes"].contains(rawVisible) {
                explicitVisibility = true
            } else if ["0", "false", "no"].contains(rawVisible) {
                explicitVisibility = false
            } else {
                explicitVisibility = nil
            }
        } else {
            explicitVisibility = nil
        }

        return DockerLabelHints(
            displayTitle: displayTitle,
            description: description,
            category: category,
            iconHint: iconHint,
            webUIHint: webUIHint,
            explicitVisibility: explicitVisibility,
            stackName: stackName
        )
    }

    /// True when the image belongs to pure database, broker, cache, or runtime plumbing without an end-user Web UI.
    public static func isInfrastructureImage(_ image: String) -> Bool {
        let leaf = imageLeafName(image)
        guard !leaf.isEmpty else { return false }
        if infrastructureImages.contains(leaf) { return true }
        return infrastructureImages.contains { token in
            leaf.hasPrefix(token + "-") || leaf.hasSuffix("-" + token)
        }
    }

    public static func imageLeafName(_ image: String) -> String {
        let withoutDigest = image
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(separator: "@", maxSplits: 1)
            .first
            .map(String.init) ?? ""
        let lastSegment = withoutDigest.split(separator: "/").last.map(String.init) ?? withoutDigest
        return lastSegment.split(separator: ":").first.map(String.init) ?? lastSegment
    }

    /// Applies an explicit port or sub-path hint from container labels onto a candidate base endpoint.
    public static func resolveCandidateEndpoint(
        baseEndpoint: URL?,
        fallbackHostURL: URL?,
        labelHints: DockerLabelHints?
    ) -> URL? {
        guard let hint = labelHints?.webUIHint, !hint.isEmpty else {
            return baseEndpoint
        }
        if hint.hasPrefix("/") {
            guard let targetBase = baseEndpoint ?? fallbackHostURL,
                  var components = URLComponents(url: targetBase, resolvingAgainstBaseURL: false) else {
                return baseEndpoint
            }
            components.path = hint
            return components.url ?? baseEndpoint
        }
        let normalizedHint = hint.replacingOccurrences(of: "<host>", with: "redacted-host")
        if let hintComponents = URLComponents(string: normalizedHint),
           let scheme = hintComponents.scheme,
           ["http", "https"].contains(scheme.lowercased()) {
            let host = hintComponents.host ?? ""
            if host.isEmpty || host.contains("[") || ["localhost", "127.0.0.1", "0.0.0.0", "redacted-host"].contains(host.lowercased()) {
                guard let targetBase = baseEndpoint ?? fallbackHostURL,
                      var merged = URLComponents(url: targetBase, resolvingAgainstBaseURL: false) else {
                    return baseEndpoint
                }
                merged.scheme = scheme.lowercased()
                if let port = hintComponents.port {
                    merged.port = port
                }
                if !hintComponents.path.isEmpty {
                    merged.path = hintComponents.path
                }
                return merged.url ?? baseEndpoint
            }
            var safeComponents = hintComponents
            safeComponents.user = nil
            safeComponents.password = nil
            return safeComponents.url ?? baseEndpoint
        }
        return baseEndpoint
    }

    /// Probes a candidate HTTP/HTTPS URL cleanly with no stored cookies or credentials to verify it serves a Web UI.
    public static func probeWebUI(
        url: URL,
        serviceName: String = "",
        image: String = "",
        labels: DockerLabelHints? = nil,
        timeout: TimeInterval = 1.8,
        transport: ProbeTransport? = nil
    ) async -> WebUIProbeResult? {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue("text/html,application/xhtml+xml;q=0.9,*/*;q=0.5", forHTTPHeaderField: "Accept")

        let executor = transport ?? defaultTransport(timeout: timeout)
        guard let snapshot = try? await executor(request) else {
            return nil
        }

        let resolvedURL = snapshot.finalURL ?? url
        let normalizedType = snapshot.contentType?.lowercased() ?? ""
        let bodyString = decodeHTMLSnippet(snapshot.bodyPrefix)
        let title = extractHTMLTitle(from: bodyString)
        let looksHTML = isHTMLPayload(contentType: normalizedType, bodySnippet: bodyString)

        let isWebUI: Bool
        switch snapshot.statusCode {
        case 200 ..< 400:
            isWebUI = looksHTML || normalizedType.isEmpty && title != nil
        case 401:
            isWebUI = looksHTML || normalizedType.contains("html") || snapshot.bodyPrefix.isEmpty
        case 403:
            isWebUI = looksHTML
        default:
            isWebUI = false
        }

        guard isWebUI else {
            return WebUIProbeResult(
                finalURL: resolvedURL,
                statusCode: snapshot.statusCode,
                isWebUI: false,
                pageTitle: title,
                inferredCategory: nil
            )
        }

        let inferred = inferCategory(
            name: serviceName,
            image: image,
            title: title,
            labels: labels
        )
        return WebUIProbeResult(
            finalURL: resolvedURL,
            statusCode: snapshot.statusCode,
            isWebUI: true,
            pageTitle: title,
            inferredCategory: inferred
        )
    }

    public static func extractHTMLTitle(from data: Data) -> String? {
        extractHTMLTitle(from: decodeHTMLSnippet(data))
    }

    public static func extractHTMLTitle(from html: String) -> String? {
        guard !html.isEmpty else { return nil }
        let pattern = #"<title\b[^>]*>(.*?)</title>"#
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else {
            return nil
        }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let match = regex.firstMatch(in: html, options: [], range: range),
              match.numberOfRanges > 1,
              let titleRange = Range(match.range(at: 1), in: html) else {
            return nil
        }
        let rawTitle = String(html[titleRange])
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let decoded = decodeHTMLEntities(rawTitle).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !decoded.isEmpty else { return nil }
        if unhelpfulHTMLTitles.contains(decoded.lowercased()) {
            return nil
        }
        return String(decoded.prefix(80))
    }

    public static func inferCategory(
        name: String,
        image: String,
        title: String? = nil,
        labels: DockerLabelHints? = nil
    ) -> NASServiceCategory {
        if let explicit = labels?.category {
            return explicit
        }
        let combinedHints = [image, title, labels?.description, labels?.stackName]
            .compactMap { $0 }
            .joined(separator: " ")
        if let matched = NASServiceCategory.matching(name: name, detail: combinedHints) {
            return matched
        }

        let text = ([name, image, title ?? "", labels?.description ?? ""]
            .joined(separator: " "))
            .lowercased()
        let mediaTokens = [
            "video", "movie", "film", "music", "audio", "podcast", "audiobook",
            "photo", "gallery", "iptv", "tv", "cinema", "comic", "manga", "ebook", "plex", "media",
        ]
        if mediaTokens.contains(where: { text.contains($0) }) {
            return .media
        }
        let downloadTokens = [
            "download", "torrent", "magnet", "nzb", "usenet", "aria", "rss", "indexer", "grabber",
        ]
        if downloadTokens.contains(where: { text.contains($0) }) {
            return .downloads
        }
        let networkTokens = [
            "proxy", "vpn", "dns", "adblock", "firewall", "gateway", "tunnel",
            "route", "clash", "mihomo", "tailscale", "wireguard", "ddns", "nginx", "traefik", "caddy",
        ]
        if networkTokens.contains(where: { text.contains($0) }) {
            return .network
        }
        return .tools
    }

    /// Formats a shareable diagnostic using only known categories and structured values.
    /// In particular, a display name may already contain an arbitrary Docker label value.
    public static func redactedFingerprint(
        source: String,
        serviceName: String,
        imageOrPackage: String,
        ports: [String],
        category: String,
        visibilityReason: String,
        sniffedTitle: String? = nil,
        endpoint: URL? = nil,
        labels: [String: String] = [:]
    ) -> String {
        var lines: [String] = [
            "Nastart Service Fingerprint (Redacted)",
            "source: \(fingerprintSources.contains(source) ? source : "unknown")",
            "category: \(NASServiceCategory(rawValue: category)?.rawValue ?? "unknown")",
            "visibility: \(fingerprintVisibilityReasons.contains(visibilityReason) ? visibilityReason : "unknown")",
        ]
        if let product = MediaServiceProduct.hint(name: serviceName, detail: imageOrPackage) {
            lines.append("productHint: \(product.rawValue)")
        }
        if let sniffedTitle, !sniffedTitle.isEmpty {
            lines.append("webTitle: present")
        }
        let safePorts = ports
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { port in
                port.range(of: #"^[0-9]{1,5}(?: *(?:->|→) *[0-9]{1,5})?(?:/(?:tcp|udp))?$"#, options: .regularExpression) != nil &&
                    port.split(whereSeparator: { !$0.isASCII || !$0.isNumber }).allSatisfy { value in
                        Int(value).map { (1...65_535).contains($0) } ?? false
                    }
            }
        if !safePorts.isEmpty {
            lines.append("ports: \(safePorts.joined(separator: ", "))")
        }
        if let endpoint, let scheme = endpoint.scheme?.lowercased(), ["http", "https"].contains(scheme), endpoint.host != nil {
            let portPart = endpoint.port.flatMap { (1...65_535).contains($0) ? ":\($0)" : nil } ?? ""
            let pathPart = endpoint.path.isEmpty || endpoint.path == "/" ? "/" : "/<path>"
            lines.append("endpointShape: \(scheme)://<host>\(portPart)\(pathPart)")
        }
        let safeLabels = labels.compactMap { key, value -> String? in
            let key = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            switch key {
            case "nastart.category", "homepage.group":
                return parseCategoryHint(value).map { "\(key)=\($0.rawValue)" }
            case "nastart.hidden", "nastart.visible":
                switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                case "1", "true", "yes": return "\(key)=true"
                case "0", "false", "no": return "\(key)=false"
                default: return nil
                }
            default: return nil
            }
        }.sorted()
        if !safeLabels.isEmpty {
            lines.append("labels: \(safeLabels.joined(separator: "; "))")
        }
        return lines.joined(separator: "\n")
    }

    private static let fingerprintSources: Set<String> = [
        "dsm", "container", "reverseProxy", "package", "manual", "Docker", "容器", "套件",
    ]

    private static let fingerprintVisibilityReasons: Set<String> = [
        "已停止", "后端基础设施", "自动嗅探 · Web", "已识别 Web UI", "NAS 套件", "未开放端口", "无网页或未识别",
        "launchpad.visibility.reason.core_nas", "launchpad.visibility.reason.synology_app",
        "launchpad.visibility.reason.web_ui", "launchpad.visibility.reason.sniffed_web_ui",
        "launchpad.visibility.reason.no_endpoint", "launchpad.visibility.reason.manual",
        "launchpad.visibility.reason.system_unknown",
    ]

    private static func defaultTransport(timeout: TimeInterval) -> ProbeTransport {
        { request in
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = timeout
            config.timeoutIntervalForResource = timeout + 0.5
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.urlCache = nil
            let session = URLSession(configuration: config)
            defer { session.finishTasksAndInvalidate() }

            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            var prefix = Data()
            prefix.reserveCapacity(8192)
            for try await byte in bytes {
                prefix.append(byte)
                if prefix.count >= maxSniffBodyBytes {
                    break
                }
                if prefix.count >= 128, byte == UInt8(ascii: ">"),
                   let tail = String(data: prefix.suffix(12), encoding: .utf8)?.lowercased(),
                   tail.contains("</title>") {
                    break
                }
            }
            return HTTPResponseSnapshot(
                statusCode: http.statusCode,
                contentType: http.value(forHTTPHeaderField: "Content-Type"),
                finalURL: http.url ?? response.url,
                bodyPrefix: prefix
            )
        }
    }

    private static func decodeHTMLSnippet(_ data: Data) -> String {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func isHTMLPayload(contentType: String, bodySnippet: String) -> Bool {
        if contentType.contains("text/html") || contentType.contains("application/xhtml+xml") {
            return true
        }
        let lower = bodySnippet.lowercased()
        return lower.contains("<!doctype html")
            || lower.contains("<html")
            || lower.contains("<title")
            || lower.contains("<head")
    }

    private static func firstNonEmpty(_ dict: [String: String], keys: [String]) -> String? {
        for key in keys {
            if let value = dict[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func parseCategoryHint(_ raw: String?) -> NASServiceCategory? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !raw.isEmpty else {
            return nil
        }
        if ["favorite", "favorites", "常用", "核心"].contains(raw) { return .favorites }
        if ["media", "影音", "媒体", "music", "video", "photo"].contains(raw) { return .media }
        if ["download", "downloads", "下载"].contains(raw) { return .downloads }
        if ["network", "网络", "proxy", "dns"].contains(raw) { return .network }
        if ["tool", "tools", "工具", "utility", "utilities"].contains(raw) { return .tools }
        return NASServiceCategory.matching(name: raw)
    }

    private static func sanitizeWebHintURL(_ raw: String) -> String? {
        var normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.hasPrefix("/") {
            return normalized.split(separator: "?", maxSplits: 1).first.map(String.init)
        }
        normalized = normalized.replacingOccurrences(of: "[IP]", with: "localhost")
        if let portRegex = try? NSRegularExpression(pattern: #"\[PORT:(\d+)\]"#) {
            let range = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
            normalized = portRegex.stringByReplacingMatches(in: normalized, range: range, withTemplate: "$1")
        }
        guard var components = URLComponents(string: normalized) else {
            return nil
        }
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        if let host = components.host, !host.isEmpty,
           !["localhost", "127.0.0.1", "0.0.0.0"].contains(host.lowercased()) {
            components.host = "redacted-host"
        }
        return components.string?.replacingOccurrences(of: "redacted-host", with: "<host>")
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        var result = text
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")

        guard let regex = try? NSRegularExpression(pattern: #"&#(x?[0-9a-fA-F]+);"#) else {
            return result
        }
        let matches = regex.matches(in: result, range: NSRange(result.startIndex..<result.endIndex, in: result))
        for match in matches.reversed() {
            guard let fullRange = Range(match.range, in: result),
                  let codeRange = Range(match.range(at: 1), in: result) else { continue }
            let token = String(result[codeRange])
            let scalarValue: UInt32?
            if token.lowercased().hasPrefix("x") {
                scalarValue = UInt32(token.dropFirst(), radix: 16)
            } else {
                scalarValue = UInt32(token, radix: 10)
            }
            if let scalarValue, let scalar = UnicodeScalar(scalarValue) {
                result.replaceSubrange(fullRange, with: String(scalar))
            }
        }
        return result
    }
}
