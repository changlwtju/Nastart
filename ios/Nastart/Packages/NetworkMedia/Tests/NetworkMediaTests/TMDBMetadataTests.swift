import XCTest
import Security
@testable import NetworkMedia

private final class FakeTMDB: TMDBTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var routes: [String: (Int, String)] = [:]
    private var captured: [URLRequest] = []
    var unreachableHosts: Set<String> = []
    var requests: [URLRequest] { lock.withLock { captured } }
    func route(_ path: String, status: Int = 200, _ body: String) { lock.withLock { routes[path] = (status, body) } }
    func response(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        if lock.withLock({ unreachableHosts.contains(url.host ?? "") }) {
            lock.withLock { captured.append(request) }
            throw URLError(.timedOut)
        }
        var key = url.path
        if let language = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "language" })?.value,
           lock.withLock({ routes[key + "#" + language] != nil }) { key += "#" + language }
        if let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "query" })?.value,
           lock.withLock({ routes[key + "?" + query] != nil }) { key += "?" + query }
        if let languages = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "include_image_language" })?.value,
           lock.withLock({ routes[key + "#" + languages] != nil }) { key += "#" + languages }
        let (status, body) = lock.withLock { () -> (Int, String) in
            captured.append(request)
            return routes[key] ?? (404, "{}")
        }
        return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

private final class Clock: @unchecked Sendable {
    var date = Date(timeIntervalSince1970: 1_800_000_000)
}

final class TMDBMetadataTests: XCTestCase {
    private var directory: URL!
    private let token = String(repeating: "t", count: 40)
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: directory) }
    private func service(_ fake: FakeTMDB, clock: Clock = Clock(), credential: String? = nil) -> TMDBService {
        let text = credential ?? token
        return TMDBService(directory: directory, transport: fake, language: "zh-CN", now: { clock.date }, credential: { TMDBCredential(text) })
    }
    private func candidate(_ id: Int, _ title: String, _ date: String? = nil) -> TMDBMatcher.Candidate {
        TMDBMatcher.Candidate(id: id, title: title, releaseDate: date)
    }
    private let kungFu = #"{"title":"功夫","original_title":"功夫","release_date":"2004-12-23","overview":"斧头帮","tagline":null,"runtime":99,"vote_average":7.8,"vote_count":10,"genres":[{"name":"喜剧"}],"production_companies":[{"name":"Star Overseas"}],"poster_path":"/abc_1.jpg","backdrop_path":"/../evil","credits":{"cast":[{"name":"周星驰","character":"阿星"},{"name":"元秋","character":""}],"crew":[{"name":"周星驰","job":"Director"},{"name":"X","job":"Writer"}]}}"#

    func testMatcherAcceptsOnlyCertainResults() {
        let movie = TMDBLookup(kind: .movie, title: "功夫", year: 2004)
        XCTAssertEqual(TMDBMatcher.choose([candidate(1, "功夫", "2004-12-23"), candidate(2, "功夫", "1970-01-01")], lookup: movie, query: "功夫"), 1)
        XCTAssertEqual(TMDBMatcher.choose([candidate(1, "功夫", "2005-01-01")], lookup: movie, query: "功夫"), 1)
        XCTAssertNil(TMDBMatcher.choose([candidate(1, "功夫", "1990-01-01")], lookup: movie, query: "功夫"), "wrong year")
        XCTAssertNil(TMDBMatcher.choose([candidate(1, "功夫")], lookup: movie, query: "功夫"), "undated result cannot confirm a year")
        let noYear = TMDBLookup(kind: .movie, title: "功夫")
        XCTAssertNil(TMDBMatcher.choose([candidate(1, "功夫", "2004-01-01"), candidate(2, "功夫", "1970-01-01")], lookup: noYear, query: "功夫"), "ambiguous")
        XCTAssertNil(TMDBMatcher.choose([candidate(1, "功夫熊猫", "2008-01-01")], lookup: noYear, query: "功夫"), "another film sharing a prefix")
        XCTAssertEqual(TMDBMatcher.choose([candidate(1, "Kung-Fu: HUSTLE", "2004-01-01")], lookup: noYear, query: "Kung Fu Hustle"), 1, "punctuation and case")
    }
    func testMatcherAcceptsOneSubtitledSequelButPrefersExact() {
        let lookup = TMDBLookup(kind: .movie, title: "奇异博士2")
        XCTAssertEqual(TMDBMatcher.choose([candidate(9, "奇异博士2：疯狂多元宇宙", "2022-01-01")], lookup: lookup, query: "奇异博士2"), 9)
        XCTAssertNil(TMDBMatcher.choose([candidate(1, "奇异博士2：甲"), candidate(2, "奇异博士2：乙")], lookup: lookup, query: "奇异博士2"))
        XCTAssertEqual(TMDBMatcher.choose([candidate(1, "奇异博士2：甲"), candidate(2, "奇异博士2")], lookup: lookup, query: "奇异博士2"), 2)
    }
    func testShowFolderYearMayBeLaterThanFirstAirDate() {
        let lookup = TMDBLookup(kind: .tv, title: "火影忍者", year: 2010)
        let show = TMDBMatcher.Candidate(id: 3, name: "火影忍者", firstAirDate: "2002-10-03")
        XCTAssertEqual(TMDBMatcher.choose([show], lookup: lookup, query: "火影忍者"), 3)
    }
    func testSearchTitlesSplitAReleaseNameHoldingTwoTitles() {
        XCTAssertEqual(TMDBLookup(kind: .movie, title: "功夫 Kung Fu Hustle").searchTitles, ["功夫 Kung Fu Hustle", "功夫", "Kung Fu Hustle"])
        XCTAssertEqual(TMDBLookup(kind: .movie, title: "Inception").searchTitles, ["Inception"])
    }
    func testMatchMapsDetailsAndRejectsUnsafeImagePath() async throws {
        let fake = FakeTMDB()
        fake.route("/3/search/movie", #"{"results":[{"id":11,"title":"功夫","release_date":"2004-12-23"}]}"#)
        fake.route("/3/movie/11", kungFu)
        let match = try await service(fake).match(TMDBLookup(kind: .movie, title: "功夫", year: 2004))
        XCTAssertEqual(match?.id, 11); XCTAssertEqual(match?.runtimeMinutes, 99); XCTAssertEqual(match?.directors, ["周星驰"])
        XCTAssertEqual(match?.cast, [.init(name: "周星驰", role: "阿星"), .init(name: "元秋", role: "演员")])
        XCTAssertEqual(match?.posterPath, "/abc_1.jpg"); XCTAssertNil(match?.backdropPath)
    }
    func testMovieSearchAndDetailsKeepPosterAndBackdropIndependent() async throws {
        let fake = FakeTMDB()
        fake.route("/3/search/movie", #"{"results":[{"id":78,"title":"星海剧场版：远航"}]}"#)
        fake.route("/3/movie/78", #"{"title":"星海剧场版：远航","overview":"影片简介","poster_path":null,"backdrop_path":"/wide.png"}"#)
        let titles = ["星海剧场版 远航", "星海剧场版远航", "星海剧场版：远航"]
        let metadata = service(fake)
        for title in titles {
            let value = try await metadata.match(TMDBLookup(kind: .movie, title: title))
            let match = try XCTUnwrap(value)
            XCTAssertEqual(match.id, 78)
            XCTAssertNil(match.posterPath)
            XCTAssertEqual(match.backdropPath, "/wide.png")
        }
        let requests = fake.requests
        XCTAssertTrue(requests.contains { $0.url?.path == "/3/search/movie" })
        XCTAssertTrue(requests.contains { $0.url?.path == "/3/movie/78" })
        XCTAssertFalse(requests.contains { $0.url?.path.hasSuffix("/images") == true })
    }
    #if DEBUG
    func testDebugInventoryReadsNoCacheAndKeepsComparisonIndependent() async throws {
        let fake = FakeTMDB(), trace = ArtworkTraceRecorder()
        let lookup = TMDBLookup(kind: .movie, title: "诊断用途的合成标题")
        fake.route("/3/search/movie", #"{"results":[]}"#)
        fake.route("/3/movie/88", #"{"title":"合成对照","overview":"简介","poster_path":"/portrait.png"}"#)
        fake.route("/3/movie/88/images", #"{"posters":[],"backdrops":[]}"#)
        let service = TMDBService(directory: directory, transport: fake, trace: trace.sink, credential: { TMDBCredential(String(repeating: "f", count: 40)) })
        let match = try await service.inspectUncachedLookup(lookup)
        XCTAssertNil(match)
        try await service.inspectComparisonDetail(lookup, providerID: 88)
        try await service.inspectImageList(for: lookup, providerID: 88, includeNeutral: false)
        let afterComparison = try await service.inspectUncachedLookup(lookup)
        XCTAssertNil(afterComparison)
        XCTAssertEqual(fake.requests.compactMap { $0.url?.path }, ["/3/search/movie", "/3/movie/88", "/3/movie/88/images", "/3/search/movie"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testArtworkDiagnosticsSeparateSearchDetailsAndExplicitImageLists() async throws {
        let fake = FakeTMDB(), trace = ArtworkTraceRecorder()
        let key = String(repeating: "a1", count: 16)
        let lookup = TMDBLookup(kind: .movie, title: "星海剧场版 远航")
        fake.route("/3/search/movie", #"{"results":[{"id":78,"title":"星海剧场版：远航"}]}"#)
        fake.route("/3/movie/78", #"{"title":"星海剧场版：远航","overview":"影片简介","poster_path":null,"backdrop_path":"/wide.png"}"#)
        fake.route("/3/movie/78/images", #"{"posters":[{"file_path":"/portrait-fr.png","iso_639_1":"fr"}],"backdrops":[{"file_path":"/wide.png","iso_639_1":null},{"file_path":"/wide-en.jpg","iso_639_1":"en"}]}"#)
        fake.route("/3/movie/78/images#zh,en,null", #"{"posters":[],"backdrops":[{"file_path":"/wide.png","iso_639_1":null},{"file_path":"/wide-en.jpg","iso_639_1":"en"}]}"#)
        let metadata = TMDBService(directory: directory, transport: fake, language: "zh-CN", trace: trace.sink, credential: { TMDBCredential(key) })
        let match = try await metadata.match(lookup)
        let id = try XCTUnwrap(match?.id)
        XCTAssertEqual(fake.requests.compactMap { $0.url?.path }, ["/3/search/movie", "/3/movie/78"])
        try await metadata.inspectImageList(for: lookup, providerID: id, includeNeutral: false)
        try await metadata.inspectImageList(for: lookup, providerID: id, includeNeutral: true)
        XCTAssertEqual(trace.events.map { "\($0.role)|\($0.stage)|\($0.result)" }, [
            "tmdb|search|http-200", "tmdb|search|count=1 selected=true", "tmdb|details|http-200",
            "tmdb-poster|details|absent", "tmdb-backdrop|details|usable",
            "tmdb|images-unfiltered|http-200", "tmdb-poster|images-unfiltered|count=1 usable=1 neutral=0",
            "tmdb-backdrop|images-unfiltered|count=2 usable=2 neutral=1",
            "tmdb|images-selected-languages|http-200", "tmdb-poster|images-selected-languages|count=0 usable=0 neutral=0",
            "tmdb-backdrop|images-selected-languages|count=2 usable=2 neutral=1"
        ])
        fake.route("/3/movie/78/images", status: 403, "{}")
        await assertThrows(TMDBError.unavailable) { try await metadata.inspectImageList(for: lookup, providerID: id, includeNeutral: false) }
        XCTAssertEqual(trace.events.last?.result, "http-403")
        XCTAssertEqual(Set(trace.events.map(\.id)).count, 1)
        XCTAssertTrue(trace.events.allSatisfy { $0.id.count == 16 })
        let log = String(describing: trace.events)
        for secret in [key, lookup.title, "/wide.png", "portrait-fr", "api.tmdb.org"] { XCTAssertFalse(log.contains(secret)) }
    }
    #endif
    func testBearerStaysInHeaderAndV3KeyInQuery() async throws {
        let fake = FakeTMDB()
        fake.route("/3/search/movie", #"{"results":[]}"#)
        _ = try await service(fake).match(TMDBLookup(kind: .movie, title: "A"))
        let bearer = try XCTUnwrap(fake.requests.first)
        XCTAssertEqual(bearer.value(forHTTPHeaderField: "Authorization"), "Bearer " + token)
        XCTAssertFalse(bearer.url!.absoluteString.contains(token))
        XCTAssertEqual(bearer.url?.host, "api.tmdb.org")

        let v3 = FakeTMDB(); v3.route("/3/authentication", "{}")
        let key = String(repeating: "a1", count: 16)
        try await service(v3, credential: key).verify(try XCTUnwrap(TMDBCredential(key)))
        let request = try XCTUnwrap(v3.requests.first)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(request.url!.query!.contains("api_key=" + key))
    }
    func testBlockedHostFallsBackAndIsNotTriedFirstAgain() async throws {
        let fake = FakeTMDB(); fake.unreachableHosts = ["api.tmdb.org"]
        fake.route("/3/search/movie", #"{"results":[]}"#)
        let service = service(fake)
        _ = try await service.match(TMDBLookup(kind: .movie, title: "A"))
        _ = try await service.match(TMDBLookup(kind: .movie, title: "B"))
        XCTAssertEqual(fake.requests.map { $0.url!.host! }, ["api.tmdb.org", "api.themoviedb.org", "api.themoviedb.org"])
    }
    func testNoHostReachableIsNotRememberedAsNoMatch() async throws {
        let fake = FakeTMDB(); fake.unreachableHosts = ["api.tmdb.org", "api.themoviedb.org"]
        let service = service(fake)
        let lookup = TMDBLookup(kind: .movie, title: "A")
        await assertThrows(TMDBError.unavailable) { _ = try await service.match(lookup) }
        fake.unreachableHosts = []
        fake.route("/3/search/movie", #"{"results":[{"id":11,"title":"A"}]}"#); fake.route("/3/movie/11", kungFu)
        let match = try await service.match(lookup)
        XCTAssertEqual(match?.id, 11)
    }
    func testCredentialNeverAppearsInItsDescription() throws {
        let credential = try XCTUnwrap(TMDBCredential("  " + token + "\n"))
        XCTAssertEqual(credential.value, token)
        XCTAssertFalse(String(describing: credential).contains(token))
        XCTAssertNil(TMDBCredential("has space in the middle of it"))
    }
    func testFailuresAreNotRememberedButNoMatchIsUntilItExpires() async throws {
        let fake = FakeTMDB(), clock = Clock(), service = service(fake, clock: clock)
        let lookup = TMDBLookup(kind: .movie, title: "A")
        fake.route("/3/search/movie", status: 401, "{}")
        await assertThrows(TMDBError.invalidCredential) { _ = try await service.match(lookup) }
        fake.route("/3/search/movie", #"{"results":[]}"#)
        let first = try await service.match(lookup); XCTAssertNil(first)
        let count = fake.requests.count
        let second = try await service.match(lookup); XCTAssertNil(second)
        XCTAssertEqual(fake.requests.count, count, "remembered")
        clock.date.addTimeInterval(TMDBService.noMatchRetention + 1)
        _ = try await service.match(lookup)
        XCTAssertEqual(fake.requests.count, count + 1, "asks again after expiry")
    }
    func testMatchIsNotKeptPastSixMonths() async throws {
        let fake = FakeTMDB(), clock = Clock(), service = service(fake, clock: clock)
        fake.route("/3/search/movie", #"{"results":[{"id":11,"title":"功夫"}]}"#); fake.route("/3/movie/11", kungFu)
        let lookup = TMDBLookup(kind: .movie, title: "功夫")
        _ = try await service.match(lookup)
        let count = fake.requests.count
        clock.date.addTimeInterval(TMDBService.retention - 60)
        _ = try await service.match(lookup); XCTAssertEqual(fake.requests.count, count)
        clock.date.addTimeInterval(120)
        _ = try await service.match(lookup); XCTAssertGreaterThan(fake.requests.count, count)
    }
    func testKnownIDSkipsSearchAndUnknownIDFallsBackToSearch() async throws {
        let fake = FakeTMDB()
        fake.route("/3/movie/11", kungFu)
        _ = try await service(fake).match(TMDBLookup(kind: .movie, title: "别名", knownID: 11))
        XCTAssertFalse(fake.requests.contains { $0.url!.path.contains("search") })

        let stale = FakeTMDB()
        stale.route("/3/search/movie", #"{"results":[{"id":11,"title":"功夫"}]}"#); stale.route("/3/movie/11", kungFu)
        let match = try await service(stale).match(TMDBLookup(kind: .movie, title: "功夫", knownID: 999))
        XCTAssertEqual(match?.id, 11)
    }
    func testSecondTitleIsTriedAndEnglishOverviewFillsAnEmptyOne() async throws {
        let fake = FakeTMDB()
        fake.route("/3/search/movie", #"{"results":[]}"#)
        fake.route("/3/search/movie?Kung Fu Hustle", #"{"results":[{"id":11,"title":"Kung Fu Hustle"}]}"#)
        fake.route("/3/movie/11", #"{"title":"功夫","overview":""}"#)
        fake.route("/3/movie/11#en-US", #"{"title":"Kung Fu Hustle","overview":"Axe gang"}"#)
        let match = try await service(fake).match(TMDBLookup(kind: .movie, title: "功夫 Kung Fu Hustle"))
        XCTAssertEqual(match?.overview, "Axe gang")
    }
    func testRateLimitBlocksUntilRetryWindowPasses() async throws {
        let fake = FakeTMDB(), clock = Clock(), service = service(fake, clock: clock)
        fake.route("/3/search/movie", status: 429, "{}")
        let lookup = TMDBLookup(kind: .movie, title: "A")
        await assertThrows(TMDBError.rateLimited) { _ = try await service.match(lookup) }
        let count = fake.requests.count
        await assertThrows(TMDBError.rateLimited) { _ = try await service.match(lookup) }
        XCTAssertEqual(fake.requests.count, count, "no request inside the window")
        clock.date.addTimeInterval(11)
        fake.route("/3/search/movie", #"{"results":[]}"#)
        _ = try await service.match(lookup)
        XCTAssertEqual(fake.requests.count, count + 1)
    }
    func testImagePathMustBeAPlainFileName() async {
        let service = service(FakeTMDB())
        await assertThrows(TMDBError.unavailable) { _ = try await service.image(path: "/../../evil.jpg", size: .poster) }
        XCTAssertNil(TMDBMatcher.validImagePath("https://evil.example/a.jpg"))
        XCTAssertEqual(TMDBMatcher.validImagePath("/a-B_9.jpg"), "/a-B_9.jpg")
    }
    func testFillingKeepsEveryLocalFact() {
        var local = LocalMediaDetails()
        local.originalTitle = "本地原名"; local.rating = 9; local.genres = ["本地"]; local.video = "HEVC"
        local.directors = ["本地导演"]
        let match = TMDBMatch(id: 1, kind: .movie, title: "T", originalTitle: "O", tagline: "G", runtimeMinutes: 99, rating: 1,
            genres: ["远端"], studios: ["S"], directors: ["D"], cast: [.init(name: "C", role: "R")])
        let filled = match.filling(local, displayTitle: "T")
        XCTAssertEqual(filled.originalTitle, "本地原名"); XCTAssertEqual(filled.rating, 9); XCTAssertEqual(filled.genres, ["本地"])
        XCTAssertEqual(filled.directors, ["本地导演"]); XCTAssertEqual(filled.video, "HEVC")
        XCTAssertEqual(filled.runtimeMinutes, 99); XCTAssertEqual(filled.studios, ["S"]); XCTAssertEqual(filled.people.first?.name, "C")
        XCTAssertNil(match.filling(nil, displayTitle: "O").originalTitle, "no repeat of the displayed title")
    }
    func testDecodesAndFillsActorAndDirectorProfilePaths() async throws {
        let fake = FakeTMDB()
        fake.route("/3/search/movie", #"{"results":[{"id":55,"title":"变形金刚2","release_date":"2009-06-24"}]}"#)
        fake.route("/3/movie/55", #"""
        {"title":"变形金刚2","credits":{
            "cast":[
                {"name":"Shia LaBeouf","character":"Sam Witwicky","profile_path":"/sam.jpg"},
                {"name":"Megan Fox","character":"Mikaela","profile_path":"/megan.jpg"}
            ],
            "crew":[
                {"name":"Michael Bay","job":"Director","profile_path":"/bay.jpg"}
            ]
        }}
        """#)
        let service = service(fake)
        let match = try await service.match(.init(kind: .movie, title: "变形金刚2", year: 2009))
        XCTAssertEqual(match?.cast.first?.profilePath, "/sam.jpg")
        XCTAssertEqual(match?.directorProfiles?["michael bay"], "/bay.jpg")

        var nfoLocal = LocalMediaDetails()
        nfoLocal.directors = ["Michael Bay"]
        nfoLocal.people = [.init(name: "Shia LaBeouf", role: "Sam")]
        let enriched = match?.filling(nfoLocal, displayTitle: "变形金刚2")
        let display = enriched?.displayPeople ?? []
        XCTAssertEqual(display.first(where: { $0.name == "Michael Bay" })?.profilePath, "/bay.jpg")
        XCTAssertEqual(display.first(where: { $0.name == "Shia LaBeouf" })?.profilePath, "/sam.jpg")
    }
    private func assertThrows(_ expected: TMDBError, file: StaticString = #filePath, line: UInt = #line, _ body: () async throws -> Void) async {
        do { try await body(); XCTFail("did not throw", file: file, line: line) }
        catch { XCTAssertEqual(error as? TMDBError, expected, file: file, line: line) }
    }
}

private final class InMemoryKeychainBox: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String: (data: Data, accessible: String)] = [:]
    var updateCalls = 0
    var addCalls = 0
    var deleteCalls = 0
    var queuedUpdateStatuses: [OSStatus] = []
    var nextAddStatus: OSStatus?

    private func entryKey(_ query: [String: Any]) -> String {
        let service = query[kSecAttrService as String] as? String ?? ""
        let account = query[kSecAttrAccount as String] as? String ?? ""
        let sync = (query[kSecAttrSynchronizable as String] as? Bool) ?? false
        return "\(service)|\(account)|\(sync)"
    }

    var backend: TMDBCredentialVault.KeychainBackend {
        TMDBCredentialVault.KeychainBackend(
            copyMatching: { [self] query in
                lock.withLock {
                    guard let entry = entries[entryKey(query)] else {
                        return (errSecItemNotFound, nil)
                    }
                    return (errSecSuccess, entry.data)
                }
            },
            update: { [self] query, attributes in
                lock.withLock {
                    updateCalls += 1
                    if !queuedUpdateStatuses.isEmpty {
                        return queuedUpdateStatuses.removeFirst()
                    }
                    let key = entryKey(query)
                    guard var existing = entries[key] else {
                        return errSecItemNotFound
                    }
                    if let data = attributes[kSecValueData as String] as? Data {
                        existing.data = data
                    }
                    if let accessible = attributes[kSecAttrAccessible as String] as? String {
                        existing.accessible = accessible
                    }
                    entries[key] = existing
                    return errSecSuccess
                }
            },
            add: { [self] attributes in
                lock.withLock {
                    addCalls += 1
                    if let forced = nextAddStatus {
                        nextAddStatus = nil
                        return forced
                    }
                    let key = entryKey(attributes)
                    guard entries[key] == nil else {
                        return errSecDuplicateItem
                    }
                    guard let data = attributes[kSecValueData as String] as? Data else {
                        return errSecParam
                    }
                    let accessible = attributes[kSecAttrAccessible as String] as? String ?? ""
                    entries[key] = (data, accessible)
                    return errSecSuccess
                }
            },
            delete: { [self] query in
                lock.withLock {
                    deleteCalls += 1
                    let removed = entries.removeValue(forKey: entryKey(query))
                    return removed == nil ? errSecItemNotFound : errSecSuccess
                }
            }
        )
    }
}

final class TMDBCredentialVaultTests: XCTestCase {
    func testFirstSaveReplaceFailurePreservesOldKeyAndExplicitDelete() throws {
        let keychain = InMemoryKeychainBox()
        let store = TMDBCredentialVault.Store(
            service: "tests.tmdb.\(UUID().uuidString)",
            account: "api-credential",
            backend: keychain.backend
        )
        let firstKey = try XCTUnwrap(TMDBCredential(String(repeating: "a1", count: 16)))
        let secondKey = try XCTUnwrap(TMDBCredential(String(repeating: "b2", count: 16)))
        let failedKey = try XCTUnwrap(TMDBCredential(String(repeating: "c3", count: 16)))

        XCTAssertNil(store.load())

        // 1. First save writes when item is absent without deleting.
        try store.save(firstKey)
        XCTAssertEqual(store.load()?.value, firstKey.value)
        XCTAssertEqual(keychain.deleteCalls, 0)
        XCTAssertEqual(keychain.addCalls, 1)

        // 2. Replace updates existing item in place without calling delete.
        try store.save(secondKey)
        XCTAssertEqual(store.load()?.value, secondKey.value)
        XCTAssertEqual(keychain.deleteCalls, 0)
        XCTAssertEqual(keychain.addCalls, 1)

        // 3. Failed replace must throw localStore and keep the previous credential intact.
        keychain.queuedUpdateStatuses = [errSecInteractionNotAllowed]
        XCTAssertThrowsError(try store.save(failedKey)) { error in
            XCTAssertEqual(error as? NetworkMediaError, .localStore)
        }
        XCTAssertEqual(keychain.deleteCalls, 0)
        XCTAssertEqual(store.load()?.value, secondKey.value)

        // 4. Simulated concurrent insert race + retry update failure still keeps existing credential.
        keychain.queuedUpdateStatuses = [errSecItemNotFound, errSecIO]
        keychain.nextAddStatus = errSecDuplicateItem
        XCTAssertThrowsError(try store.save(failedKey)) { error in
            XCTAssertEqual(error as? NetworkMediaError, .localStore)
        }
        XCTAssertEqual(keychain.deleteCalls, 0)
        XCTAssertEqual(store.load()?.value, secondKey.value)

        // 5. Explicit remove deletes the stored credential.
        store.remove()
        XCTAssertEqual(keychain.deleteCalls, 1)
        XCTAssertNil(store.load())
    }

    func testInitialSaveFailureLeavesVaultEmpty() throws {
        let keychain = InMemoryKeychainBox()
        keychain.nextAddStatus = errSecIO
        let store = TMDBCredentialVault.Store(
            service: "tests.tmdb.\(UUID().uuidString)",
            account: "api-credential",
            backend: keychain.backend
        )
        let dummyKey = try XCTUnwrap(TMDBCredential(String(repeating: "d4", count: 16)))

        XCTAssertThrowsError(try store.save(dummyKey)) { error in
            XCTAssertEqual(error as? NetworkMediaError, .localStore)
        }
        XCTAssertEqual(keychain.deleteCalls, 0)
        XCTAssertNil(store.load())
    }

    #if os(iOS) || os(tvOS)
    func testLiveKeychainFirstSaveReplaceAndExplicitRemove() throws {
        let service = "tests.tmdb.live.\(UUID().uuidString)"
        var probe: CFTypeRef?
        let probeStatus = SecItemCopyMatching([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "api-credential",
            kSecAttrSynchronizable as String: false
        ] as CFDictionary, &probe)
        try XCTSkipIf(probeStatus == errSecMissingEntitlement, "Requires host app keychain entitlement")

        let store = TMDBCredentialVault.Store(
            service: service,
            account: "api-credential",
            backend: .live
        )
        defer { store.remove() }
        store.remove()

        let firstKey = try XCTUnwrap(TMDBCredential(String(repeating: "e5", count: 16)))
        let replacedKey = try XCTUnwrap(TMDBCredential(String(repeating: "f6", count: 16)))

        XCTAssertNil(store.load())
        try store.save(firstKey)
        XCTAssertEqual(store.load()?.value, firstKey.value)

        try store.save(replacedKey)
        XCTAssertEqual(store.load()?.value, replacedKey.value)

        store.remove()
        XCTAssertNil(store.load())
    }
    #endif
}
