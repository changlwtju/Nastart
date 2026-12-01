import XCTest
@testable import NetworkMedia

final class ServiceWebUIProberTests: XCTestCase {
    func testInfrastructureImagesAreDetectedAccurately() {
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("postgres:16-alpine"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("ghcr.io/linuxserver/redis:latest"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("lscr.io/mariadb@sha256:abcdef"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("containrrr/watchtower:latest"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("cloudflare/cloudflared:latest"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("tecnativa/docker-socket-proxy:0.2"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("changlwtju/nastart-agent:0.5.1"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("changlwtju/nastart-agent-proxy:0.5.1"))
        XCTAssertTrue(ServiceWebUIProber.isInfrastructureImage("changlwtju/nastart-agent-discovery:0.5.1"))

        // User-facing Web UI containers must NOT be marked as pure infrastructure.
        XCTAssertFalse(ServiceWebUIProber.isInfrastructureImage("linuxserver/jellyfin:latest"))
        XCTAssertFalse(ServiceWebUIProber.isInfrastructureImage("ghcr.io/weejeewel/wg-easy:latest"))
        XCTAssertFalse(ServiceWebUIProber.isInfrastructureImage("louislam/uptime-kuma:1"))
        XCTAssertFalse(ServiceWebUIProber.isInfrastructureImage("ghcr.io/custom/my-nas-tool:1.0"))
    }

    func testDockerLabelsFilterSensitiveKeysAndExtractHints() {
        let rawLabels: [String: String] = [
            "nastart.name": "Paperless Docs",
            "nastart.category": "media",
            "nastart.url": "https://user:secret@nas.local:8910/library?token=xyz",
            "nastart.visible": "true",
            "homepage.description": "Document archive",
            "com.docker.compose.project": "dms-stack",
            "SECRET_API_KEY": "should-never-appear",
            "traefik.http.middlewares.auth.basicauth.users": "admin:hash",
        ]

        let sanitized = ServiceWebUIProber.sanitizeDockerLabels(rawLabels)
        XCTAssertNil(sanitized["SECRET_API_KEY"])
        XCTAssertNil(sanitized["traefik.http.middlewares.auth.basicauth.users"])
        XCTAssertEqual(sanitized["nastart.url"], "https://<host>:8910/library")

        let hints = ServiceWebUIProber.parseDockerLabels(rawLabels)
        XCTAssertEqual(hints.displayTitle, "Paperless Docs")
        XCTAssertEqual(hints.category, .media)
        XCTAssertEqual(hints.description, "Document archive")
        XCTAssertEqual(hints.stackName, "dms-stack")
        XCTAssertEqual(hints.explicitVisibility, true)
    }

    func testUnraidWebUITemplateAndSubpathResolveOnBaseHost() {
        let rawLabels = [
            "net.unraid.docker.webui": "http://[IP]:[PORT:8844]/ui/",
        ]
        let hints = ServiceWebUIProber.parseDockerLabels(rawLabels)
        let resolved = ServiceWebUIProber.resolveCandidateEndpoint(
            baseEndpoint: URL(string: "http://nas-demo.invalid:8000"),
            fallbackHostURL: nil,
            labelHints: hints
        )
        XCTAssertEqual(resolved?.absoluteString, "http://nas-demo.invalid:8844/ui/")
    }

    func testHTMLTitleExtractionDecodesEntitiesAndRejectsGenericErrorTitles() {
        let validHTML = Data(
            """
            <!doctype html>
            <html><head><title>  Alist &amp; Media Hub &#39;Pro&#39;  </title></head><body>ok</body></html>
            """.utf8
        )
        XCTAssertEqual(ServiceWebUIProber.extractHTMLTitle(from: validHTML), "Alist & Media Hub 'Pro'")

        let errorHTML = Data("<html><head><title>502 Bad Gateway</title></head></html>".utf8)
        XCTAssertNil(ServiceWebUIProber.extractHTMLTitle(from: errorHTML))
    }

    func testProbeWebUIDetectsHTMLTitleAndRejectsPlainJSONAPI() async {
        let htmlURL = URL(string: "http://nas-demo.invalid:5244")!
        let htmlResult = await ServiceWebUIProber.probeWebUI(
            url: htmlURL,
            serviceName: "alist-drive",
            image: "xhofe/alist:latest",
            transport: { request in
                XCTAssertEqual(request.httpMethod, "GET")
                XCTAssertFalse(request.httpShouldHandleCookies)
                return ServiceWebUIProber.HTTPResponseSnapshot(
                    statusCode: 200,
                    contentType: "text/html; charset=utf-8",
                    finalURL: URL(string: "http://nas-demo.invalid:5244/@login"),
                    bodyPrefix: Data("<!DOCTYPE html><html><head><title>AList Drive</title></head></html>".utf8)
                )
            }
        )
        XCTAssertEqual(htmlResult?.isWebUI, true)
        XCTAssertEqual(htmlResult?.pageTitle, "AList Drive")
        XCTAssertEqual(htmlResult?.finalURL.absoluteString, "http://nas-demo.invalid:5244/@login")

        let jsonAPIResult = await ServiceWebUIProber.probeWebUI(
            url: URL(string: "http://nas-demo.invalid:6379")!,
            serviceName: "api-worker",
            image: "acme/worker:latest",
            transport: { _ in
                ServiceWebUIProber.HTTPResponseSnapshot(
                    statusCode: 404,
                    contentType: "application/json",
                    finalURL: nil,
                    bodyPrefix: Data(#"{"error":"not found"}"#.utf8)
                )
            }
        )
        XCTAssertEqual(jsonAPIResult?.isWebUI, false)
    }

    func testRedactedFingerprintStripsHostCredentialsAndPrivateRegistry() {
        let fingerprint = ServiceWebUIProber.redactedFingerprint(
            source: "Docker",
            serviceName: "custom-music",
            imageOrPackage: "10.0.0.5:5000/team/custom-music:1.2@sha256:deadbeef",
            ports: ["4533/tcp"],
            category: "media",
            visibilityReason: "sniffedWebUI",
            sniffedTitle: "Custom Music Player",
            endpoint: URL(string: "http://192.168.1.88:4533/app?token=secret"),
            labels: [
                "homepage.name": "Custom Music",
                "DATABASE_PASSWORD": "secret",
            ]
        )

        XCTAssertFalse(fingerprint.contains("192.168.1.88"))
        XCTAssertFalse(fingerprint.contains("10.0.0.5"))
        XCTAssertFalse(fingerprint.contains("secret"))
        XCTAssertFalse(fingerprint.contains("deadbeef"))
        XCTAssertTrue(fingerprint.contains("target: team/custom-music:1.2"))
        XCTAssertTrue(fingerprint.contains("endpointShape: http://<host>:4533/app"))
        XCTAssertTrue(fingerprint.contains("webTitle: Custom Music Player"))
        XCTAssertTrue(fingerprint.contains("homepage.name=Custom Music"))
    }
}
