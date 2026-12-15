import Foundation
import XCTest
@testable import NetworkMedia

final class EmbyClientTests: XCTestCase {
    private let endpoint = URL(string: "https://emby.invalid/proxy/emby")!
    private let publicInfo = #"{"ProductName":"Emby Server","Version":"4.9.0","Id":"server-a"}"#
    private let login = #"{"User":{"Id":"user-a","Name":"Viewer"},"AccessToken":"session-token","ServerId":"server-a"}"#
    private let emptyPage = #"{"Items":[],"TotalRecordCount":0}"#

    private actor Transport {
        private var responses: [PublicMediaServiceResponse]
        private(set) var requests: [URLRequest] = []

        init(_ bodies: [String]) {
            responses = bodies.map { .init(statusCode: 200, data: Data($0.utf8)) }
        }

        init(responses: [PublicMediaServiceResponse]) {
            self.responses = responses
        }

        func send(_ request: URLRequest) throws -> PublicMediaServiceResponse {
            requests.append(request)
            guard !responses.isEmpty else { throw URLError(.badServerResponse) }
            return responses.removeFirst()
        }
    }

    private func client(_ transport: Transport) throws -> EmbyClient {
        try EmbyClient(endpoint: endpoint, deviceID: "device-123", version: "0.1.0") { request, _ in
            try await transport.send(request)
        }
    }

    private func query(_ url: URL?) -> [String: String] {
        Dictionary(uniqueKeysWithValues: (url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems } ?? [])
            .compactMap { item in item.value.map { (item.name, $0) } })
    }

    func testEpisodesFollowServerPageLengthAcrossSeasons() async throws {
        let first = #"{"Items":[{"Id":"107","Name":"First","Type":"Episode","ParentIndexNumber":1,"IndexNumber":7},{"Id":"108","Name":"Finale","Type":"Episode","ParentIndexNumber":1,"IndexNumber":8}],"TotalRecordCount":4}"#
        let second = #"{"Items":[{"Id":"201","Name":"Premiere","Type":"Episode","ParentIndexNumber":2,"IndexNumber":1,"UserData":{"PlaybackPositionTicks":430000000}}]}"#
        let third = #"{"Items":[{"Id":"202","Name":"Second","Type":"Episode","ParentIndexNumber":2,"IndexNumber":2}],"TotalRecordCount":4}"#
        let transport = Transport([publicInfo, login, first, second, third])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "password")
        let episodes = try await client.episodes(session, seriesID: "show-1")

        XCTAssertEqual(episodes.map(\.id), ["107", "108", "201", "202"])
        XCTAssertEqual(episodes.first { $0.id == "201" }?.UserData?.PlaybackPositionTicks, 430000000)
        let requests = Array(await transport.requests.dropFirst(2))
        XCTAssertEqual(requests.compactMap { query($0.url)["StartIndex"] }, ["0", "2", "3"])
        for request in requests {
            XCTAssertEqual(request.url?.path, "/proxy/emby/Shows/show-1/Episodes")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Emby-Token"), "session-token")
            let params = query(request.url)
            XCTAssertEqual(params["UserId"], "user-a")
            XCTAssertEqual(params["Limit"], "100")
            XCTAssertEqual(params["EnableUserData"], "true")
            XCTAssertEqual(params["Fields"], "Overview,Chapters")
        }
    }

    func testEpisodesWithoutTotalReadToEmptyAndDeduplicateOverlaps() async throws {
        let first = #"{"Items":[{"Id":"1","Name":"One"},{"Id":"2","Name":"Two"}]}"#
        let second = #"{"Items":[{"Id":"2","Name":"Two"},{"Id":"3","Name":"Three"}]}"#
        let transport = Transport([publicInfo, login, first, second, #"{"Items":[]}"#])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "password")
        let episodes = try await client.episodes(session, seriesID: "show-1")

        XCTAssertEqual(episodes.map(\.id), ["1", "2", "3"])
        let requests = await transport.requests
        XCTAssertEqual(requests.dropFirst(2).compactMap { query($0.url)["StartIndex"] }, ["0", "2", "4"])
    }

    func testEpisodesRejectRepeatedOrMissingPagesBeforeReportedTotal() async throws {
        let first = #"{"Items":[{"Id":"1","Name":"One"}],"TotalRecordCount":2}"#
        for second in [first, #"{"Items":[]}"#] {
            let transport = Transport([publicInfo, login, first, second])
            let client = try client(transport)
            let session = try await client.signIn(username: "Viewer", password: "password")
            do {
                _ = try await client.episodes(session, seriesID: "show-1")
                XCTFail("An incomplete response cannot produce a successful episode list")
            } catch let error as URLError {
                XCTAssertEqual(error.code, .badServerResponse)
            }
            let requests = await transport.requests
            XCTAssertEqual(requests.count, 4)
        }
    }

    func testEpisodesCancellationDoesNotPublishOrRequestNextPage() async throws {
        let first = #"{"Items":[{"Id":"1","Name":"One"}],"TotalRecordCount":2}"#
        let transport = Transport([publicInfo, login, first])
        let client = try EmbyClient(endpoint: endpoint, deviceID: "device-123", version: "0.1.0") { request, _ in
            let response = try await transport.send(request)
            if request.url?.path.hasSuffix("/Episodes") == true {
                withUnsafeCurrentTask { $0?.cancel() }
            }
            return response
        }
        let session = try await client.signIn(username: "Viewer", password: "password")
        let load = Task { try await client.episodes(session, seriesID: "show-1") }
        do {
            _ = try await load.value
            XCTFail("A cancelled page request cannot publish episodes")
        } catch is CancellationError {
            let requests = await transport.requests
            XCTAssertEqual(requests.count, 3)
        }
    }

    func testFavoritesAndPlayedMutationsAreScopedToActiveUser() async throws {
        let initial = #"{"Id":"100","Name":"Film","Type":"Movie","UserData":{"PlaybackPositionTicks":770000000,"Played":false,"IsFavorite":false}}"#
        let transport = Transport([publicInfo, login, initial, #"{"IsFavorite":true}"#,
            #"{"Played":true,"PlaybackPositionTicks":0}"#, #"{"IsFavorite":false}"#, #"{"Played":false}"#])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "password")
        let original = try await client.detail(session, itemID: "100")
        let data = try XCTUnwrap(original.UserData)
        let favorite = try await client.updateItem(session, itemID: "100", action: .favorite(true))
        let favorited = data.applying(favorite, action: .favorite(true))
        XCTAssertEqual(favorited.PlaybackPositionTicks, 770000000, "A partial favorite reply preserves the bookmark")
        XCTAssertEqual(favorited.IsFavorite, true)
        let played = try await client.updateItem(session, itemID: "100", action: .played(true))
        let watched = favorited.applying(played, action: .played(true))
        XCTAssertEqual(watched.IsFavorite, true, "A partial played reply preserves the favorite")
        XCTAssertEqual(watched.PlaybackPositionTicks, 0)
        XCTAssertEqual(watched.Played, true)
        let removed = try await client.updateItem(session, itemID: "100", action: .favorite(false))
        let unplayed = try await client.updateItem(session, itemID: "100", action: .played(false))
        XCTAssertEqual(removed.IsFavorite, false)
        XCTAssertEqual(unplayed.Played, false)
        let requests = await transport.requests
        XCTAssertEqual(requests.suffix(4).compactMap(\.httpMethod), ["POST", "POST", "DELETE", "DELETE"])
        XCTAssertEqual(requests.suffix(4).compactMap { $0.url?.path }, [
            "/proxy/emby/Users/user-a/FavoriteItems/100", "/proxy/emby/Users/user-a/PlayedItems/100",
            "/proxy/emby/Users/user-a/FavoriteItems/100", "/proxy/emby/Users/user-a/PlayedItems/100"
        ])
        for request in requests.suffix(4) {
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Emby-Token"), "session-token")
            XCTAssertNil(request.url?.query)
        }
    }

    func testFavoritePaginationAndMutationConfirmation() async throws {
        let updatedDetail = #"{"Id":"100","Name":"Film","Type":"Movie","UserData":{"IsFavorite":true}}"#
        let bodies = [publicInfo, login, emptyPage, "", updatedDetail, "", initialUnplayed]
        let transport = Transport(bodies)
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "password")
        _ = try await client.items(session, start: 48, favoritesOnly: true)
        let favorite = try await client.updateItem(session, itemID: "100", action: .favorite(true))
        XCTAssertEqual(favorite.IsFavorite, true, "Empty success is confirmed by reading the same item")
        do {
            _ = try await client.updateItem(session, itemID: "100", action: .played(true))
            XCTFail("An unconfirmed result cannot update the UI")
        } catch let error as URLError { XCTAssertEqual(error.code, .badServerResponse) }
        let requests = await transport.requests
        let params = query(requests[2].url)
        XCTAssertEqual(params["Recursive"], "true")
        XCTAssertEqual(params["IsFavorite"], "true")
        XCTAssertEqual(params["StartIndex"], "48")
        XCTAssertEqual(requests[4].httpMethod, "GET")
        XCTAssertEqual(requests[4].url?.path, "/proxy/emby/Users/user-a/Items/100")
    }

    func testItemMutationFailureIsNotRetriedAndInvalidIDNeverSent() async throws {
        let transport = Transport(responses: [
            .init(statusCode: 200, data: Data(publicInfo.utf8)),
            .init(statusCode: 200, data: Data(login.utf8)),
            .init(statusCode: 403, data: Data())
        ])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "password")
        do {
            _ = try await client.updateItem(session, itemID: "../100", action: .favorite(true))
            XCTFail("A path is not an item ID")
        } catch NetworkMediaError.invalidAddress {}
        do {
            _ = try await client.updateItem(session, itemID: "100", action: .favorite(true))
            XCTFail("Forbidden mutations must fail")
        } catch EmbyClient.Failure.http(403) {}
        let requests = await transport.requests
        XCTAssertEqual(requests.count, 3)
        XCTAssertEqual(requests.last?.url?.path, "/proxy/emby/Users/user-a/FavoriteItems/100")
    }

    private let initialUnplayed = #"{"Id":"100","Name":"Film","Type":"Movie","UserData":{"Played":false}}"#

    func testPasswordUsesVerifiedEndpointAndSeparateSession() async throws {
        let transport = Transport([publicInfo, login, publicInfo, emptyPage])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "sample password")
        let views = try await client.restore(session)
        let requests = await transport.requests
        XCTAssertTrue(views.isEmpty)
        XCTAssertEqual(session.authorization, .password)
        XCTAssertEqual(session.token, "session-token")
        XCTAssertEqual(session.serverID, "server-a")
        XCTAssertEqual(session.endpoint, endpoint)
        XCTAssertEqual(try JSONDecoder().decode(EmbySession.self, from: JSONEncoder().encode(session)), session)
        XCTAssertEqual(requests[0].url?.path, "/proxy/emby/System/Info/Public")
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "X-Emby-Token"))
        XCTAssertEqual(requests[1].httpMethod, "POST")
        XCTAssertEqual(requests[1].url?.path, "/proxy/emby/Users/AuthenticateByName")
        XCTAssertTrue(requests[1].value(forHTTPHeaderField: "X-Emby-Authorization")?.contains("DeviceId=\"device-123\"") == true)
        XCTAssertEqual(try JSONSerialization.jsonObject(with: XCTUnwrap(requests[1].httpBody)) as? [String: String],
                       ["Username": "Viewer", "Pw": "sample password"])
        XCTAssertEqual(requests[3].url?.path, "/proxy/emby/Users/user-a/Views")
        XCTAssertEqual(requests[3].value(forHTTPHeaderField: "X-Emby-Token"), "session-token")
    }

    func testRejectsOtherProductAndChangedServerBeforeSendingCredentials() async throws {
        let wrongProduct = Transport([publicInfo.replacingOccurrences(of: "Emby", with: "Jellyfin")])
        do {
            _ = try await client(wrongProduct).signIn(username: "Viewer", password: "sample password")
            XCTFail("A matching server ID alone is insufficient")
        } catch EmbyClient.Failure.wrongServer {}
        let wrongProductRequests = await wrongProduct.requests
        XCTAssertEqual(wrongProductRequests.count, 1)
        XCTAssertNil(wrongProductRequests[0].httpBody)
        let changed = Transport([publicInfo, login, publicInfo.replacingOccurrences(of: "server-a", with: "server-b")])
        let client = try client(changed)
        let session = try await client.signIn(username: "Viewer", password: "")
        do {
            _ = try await client.restore(session)
            XCTFail("A server replacement must be verified before authenticated reads")
        } catch EmbyClient.Failure.wrongServer {}
        let changedRequests = await changed.requests
        XCTAssertEqual(changedRequests.count, 3)
        XCTAssertNil(changedRequests[2].value(forHTTPHeaderField: "X-Emby-Token"))
    }

    func testAPIKeyChoosesUserAndReadsNextPage() async throws {
        let user = #"{"Id":"user-a","Name":"Viewer"}"#
        let first = #"{"Items":[{"Id":"100","Name":"First","Type":"Movie"}],"TotalRecordCount":2}"#
        let second = #"{"Items":[{"Id":"101","Name":"Second","Type":"Episode"}],"TotalRecordCount":2}"#
        let transport = Transport([publicInfo, "[\(user)]", publicInfo, user, emptyPage, first, second])
        let client = try client(transport)
        let users = try await client.users(apiKey: "api-token")
        let session = try await client.signIn(apiKey: "api-token", userID: XCTUnwrap(users.first?.id))
        let page = try await client.items(session, parentID: "10", limit: 1)
        let next = try await client.items(session, parentID: "10", start: page.Items.count, limit: 1)
        try await client.logout(session)
        let requests = await transport.requests
        XCTAssertEqual(requests.count, 7, "Disconnect must not revoke a static key")
        XCTAssertEqual(requests[1].url?.path, "/proxy/emby/Users")
        XCTAssertEqual(requests[5].url?.path, "/proxy/emby/Users/user-a/Items")
        XCTAssertEqual(requests[5].value(forHTTPHeaderField: "X-Emby-Token"), "api-token")
        XCTAssertNil(query(requests[5].url)["api_key"])
        XCTAssertEqual(query(requests[5].url)["ParentId"], "10")
        XCTAssertEqual(query(requests[5].url)["Limit"], "1")
        XCTAssertEqual(query(requests[6].url)["StartIndex"], "1")
        XCTAssertEqual(page.TotalRecordCount, 2)
        XCTAssertEqual(next.Items.map(\.id), ["101"])
    }

    func testDirectPlayAndForcedHLSUseNegotiatedSourceAndSafeOrigin() async throws {
        let playbackInfo = #"{"PlaySessionId":"play-123","MediaSources":[{"Id":"source-1","Container":"mkv","SupportsDirectPlay":true,"TranscodingUrl":"/emby/Videos/100/master.m3u8?api_key=old&VideoCodec=h264","MediaStreams":[{"Index":1,"Type":"Audio"}]}]}"#
        let foreign = playbackInfo.replacingOccurrences(of: "/emby/Videos", with: "https://other.invalid/emby/Videos")
        let transport = Transport([publicInfo, login, playbackInfo, playbackInfo, "", foreign])
        let client = try client(transport)
        let session = try await client.signIn(username: "Viewer", password: "")
        let direct = try await client.playback(session, itemID: "100")
        let hls = try await client.playback(session, itemID: "100", transcodeOnly: true, mediaSourceID: direct.mediaSourceID)
        XCTAssertEqual(direct.method, .direct)
        XCTAssertEqual(direct.url.path, "/proxy/emby/Videos/100/stream.mkv")
        XCTAssertEqual(query(direct.url)["Static"], "true")
        XCTAssertEqual(query(direct.url)["PlaySessionId"], "play-123")
        XCTAssertEqual(direct.tracks.first?.Index, 1)
        XCTAssertEqual(hls.method, .transcode)
        XCTAssertEqual(hls.url.path, "/proxy/emby/Videos/100/master.m3u8")
        XCTAssertEqual(query(hls.url)["api_key"], "session-token")
        try await client.stopTranscoding(hls, session: session)
        let requests = await transport.requests
        XCTAssertEqual(requests[4].url?.path, "/proxy/emby/Videos/ActiveEncodings")
        XCTAssertEqual(requests[4].httpMethod, "DELETE")
        XCTAssertEqual(query(requests[4].url)["DeviceId"], "device-123")
        XCTAssertEqual(query(requests[4].url)["PlaySessionId"], "play-123")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(requests[3].httpBody)) as? [String: Any])
        XCTAssertEqual(body["EnableDirectPlay"] as? Bool, false)
        XCTAssertEqual(body["MediaSourceId"] as? String, "source-1")
        XCTAssertEqual(body["StartTimeTicks"] as? Int, 0)
        do {
            _ = try await client.playback(session, itemID: "100", transcodeOnly: true)
            XCTFail("Emby credentials must not flow to a foreign media origin")
        } catch EmbyClient.Failure.noPlayableStream {}
    }

    func testPasswordCheckInsAndAPIKeyUserScopedStop() async throws {
        let user = #"{"Id":"user-a","Name":"Viewer"}"#
        let info = #"{"PlaySessionId":"play-123","MediaSources":[{"Id":"source-1","Container":"mp4","SupportsDirectPlay":true}]}"#
        let transport = Transport([publicInfo, login, info, "", "", "",
                                   publicInfo, user, emptyPage, info, "", "", ""])
        let client = try client(transport)
        let password = try await client.signIn(username: "Viewer", password: "")
        let key = "api-token"
        for authorization in [EmbySession.Authorization.password, .apiKey] {
            let session = authorization == .password ? password : try await client.signIn(apiKey: key, userID: "user-a")
            let playback = try await client.playback(session, itemID: "100")
            try await client.report(.start(positionTicks: 0), session: session, itemID: "100", playback: playback)
            try await client.report(.progress(positionTicks: 210_000_000, paused: true), session: session, itemID: "100", playback: playback)
            try await client.report(.stop(positionTicks: 220_000_000, failed: false), session: session, itemID: "100", playback: playback)
        }
        let requests = await transport.requests
        XCTAssertEqual(requests[3...5].map { $0.url?.path }, [
            "/proxy/emby/Sessions/Playing", "/proxy/emby/Sessions/Playing/Progress", "/proxy/emby/Sessions/Playing/Stopped"
        ])
        let data = try XCTUnwrap(requests[4].httpBody)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(body["PositionTicks"] as? Int, 210_000_000)
        XCTAssertEqual(body["PlaySessionId"] as? String, "play-123")
        XCTAssertEqual(body["IsPaused"] as? Bool, true)
        XCTAssertEqual(requests[10...12].map { $0.url?.path }, [
            "/proxy/emby/Users/user-a/PlayingItems/100", "/proxy/emby/Users/user-a/PlayingItems/100/Progress",
            "/proxy/emby/Users/user-a/PlayingItems/100"
        ])
        XCTAssertEqual(requests[12].httpMethod, "DELETE")
        XCTAssertEqual(query(requests[12].url)["PositionTicks"], "220000000")
    }

    func testResumeMergesServerAndLocalByTimestampAndPreservesCompletion() throws {
        func item(_ userData: String) throws -> EmbyMediaEntry {
            try JSONDecoder().decode(EmbyMediaEntry.self, from: Data(
                #"{"Id":"100","Name":"Movie","RunTimeTicks":1000000000,"UserData":"#.utf8
            ) + Data((userData + "}").utf8))
        }
        let mark = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-26T12:00:00Z"))
        let server = try item(#"{"PlaybackPositionTicks":450000000,"LastPlayedDate":"2026-11-26T12:00:00.0000000Z"}"#)
        XCTAssertEqual(EmbyResumePosition.ticks(for: server, localPosition: 20, localUpdatedAt: mark - 1), 450_000_000)
        XCTAssertEqual(EmbyResumePosition.ticks(for: server, localPosition: 20, localUpdatedAt: mark + 1), 200_000_000)
        let complete = try item(#"{"Played":true,"PlaybackPositionTicks":0}"#)
        XCTAssertEqual(EmbyResumePosition.ticks(for: complete, localPosition: 20, localUpdatedAt: mark), 0)
        let empty = try item(#"{"PlaybackPositionTicks":0}"#)
        XCTAssertEqual(EmbyResumePosition.ticks(for: empty, localPosition: 20, localUpdatedAt: mark), 200_000_000)
        let percent = try item(#"{"PlayedPercentage":25}"#)
        XCTAssertEqual(EmbyResumePosition.ticks(for: percent, localPosition: nil, localUpdatedAt: nil), 250_000_000)
    }

    func testEmbyNativeEntryRequiresVerifiedOrSavedEndpointWithoutConflict() throws {
        let candidate = MediaServiceCandidate(id: "test", name: "Emby", hint: .emby, running: true, endpoints: [endpoint])
        let verified = MediaServiceObservation(reachability: .reachable,
            identity: .init(product: .emby, serverID: "server-a"), endpoint: try MediaServiceEndpoint(endpoint))
        XCTAssertEqual(verified.nativeEndpoint(for: candidate)?.url, endpoint)
        let offline = MediaServiceObservation(reachability: .unavailable)
        XCTAssertNil(offline.nativeEndpoint(for: candidate))
        let saved = MediaServiceCandidate(id: "test", name: "Emby", hint: .emby, running: true,
                                          endpoints: [endpoint], savedLoginEndpoints: [endpoint])
        XCTAssertEqual(offline.nativeEndpoint(for: saved)?.url, endpoint)
        let conflict = MediaServiceObservation(reachability: .reachable,
            identity: .init(product: .jellyfin, serverID: "server-a"), endpoint: try MediaServiceEndpoint(endpoint))
        XCTAssertNil(conflict.nativeEndpoint(for: saved))
        XCTAssertEqual(EmbyClient.endpoints(startingAt: endpoint), [endpoint])
    }

    func testItemsPassesSearchTermRecursiveAndVideoItemTypes() async throws {
        let pageJSON = #"{"Items":[],"TotalRecordCount":0}"#
        let transport = Transport([pageJSON])
        let client = try client(transport)
        let session = EmbySession(
            endpoint: endpoint,
            serverID: "s",
            userID: "user-1",
            username: "Viewer",
            token: "tok",
            authorization: .apiKey
        )
        _ = try await client.items(session, limit: 60, searchTerm: "盗梦空间")
        let req = await transport.requests.last
        let items = URLComponents(url: try XCTUnwrap(req?.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "SearchTerm" }?.value, "盗梦空间")
        XCTAssertEqual(items.first { $0.name == "Recursive" }?.value, "true")
        XCTAssertEqual(items.first { $0.name == "IncludeItemTypes" }?.value, "Movie,Series,Episode,Video")
    }
}
