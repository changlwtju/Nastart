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

    func testFingerprintDoesNotRepeatPrivateImageNameOrURLMetadata() {
        let fingerprint = ServiceWebUIProber.redactedFingerprint(
            source: "container",
            serviceName: "Synthetic Label Title",
            imageOrPackage: "registry-fixture.invalid:5000/private-team/navidrome:1.2@sha256:deadbeef",
            ports: ["4533/tcp", "8920 -> 8921", "99999/udp", "bad-token on 4533"],
            category: "media",
            visibilityReason: "launchpad.visibility.reason.sniffed_web_ui",
            sniffedTitle: "Synthetic HTML Title",
            endpoint: URL(string: "http://fixture-user:fixture-password@media-fixture.invalid:4533/synthetic-private-path?token=fixture-token"),
            labels: ["homepage.name": "Synthetic Label Title"]
        )

        XCTAssertEqual(fingerprint, """
            Nastart Service Fingerprint (Redacted)
            source: container
            category: media
            visibility: launchpad.visibility.reason.sniffed_web_ui
            productHint: navidrome
            webTitle: present
            ports: 4533/tcp, 8920 -> 8921
            endpointShape: http://<host>:4533/<path>
            """)
    }

    func testRawAndCachedDockerLabelsUseTheSameShareableAllowlist() {
        let labels: [String: String] = [
            "com.docker.compose.project": "fixture-private-project",
            "com.docker.compose.project.working_dir": "/fixture/host/private-music",
            "com.docker.compose.project.config_files": "/fixture/host/private-music/compose.yaml",
            "com.docker.compose.config-hash": "0123456789abcdef0123456789abcdef",
            "com.docker.compose.image": "example/navidrome@sha256:abcdef0123456789",
            "org.opencontainers.image.revision": "fedcba9876543210fedcba9876543210",
            "org.opencontainers.image.title": "Synthetic Display Title",
            "nastart.url": "https://example.invalid:4533/media",
            "nastart.custom_unverified": "fixture-key-value",
            "homepage.group": "music fixture-private-group",
            "nastart.category": "MEDIA",
            "nastart.visible": " YES ",
            "nastart.hidden": "FixtureCustomFlag",
        ]

        let stored = ServiceWebUIProber.sanitizeDockerLabels(labels)
        let hints = ServiceWebUIProber.parseDockerLabels(labels)
        XCTAssertEqual(hints.displayTitle, "Synthetic Display Title")
        XCTAssertEqual(hints.stackName, "fixture-private-project")
        XCTAssertEqual(hints.webUIHint, "https://<host>:4533/media")
        XCTAssertNil(hints.explicitVisibility, "An invalid hidden override retains discovery precedence")

        func fingerprint(_ labels: [String: String]) -> String {
            ServiceWebUIProber.redactedFingerprint(source: "容器", serviceName: "Synthetic Display Title",
                imageOrPackage: "example/navidrome", ports: [], category: "media",
                visibilityReason: "已停止", labels: labels)
        }
        let expected = """
            Nastart Service Fingerprint (Redacted)
            source: 容器
            category: media
            visibility: 已停止
            productHint: navidrome
            labels: nastart.category=media; nastart.visible=true
            """
        XCTAssertEqual(fingerprint(labels), expected)
        XCTAssertEqual(fingerprint(stored), expected)
    }
}
