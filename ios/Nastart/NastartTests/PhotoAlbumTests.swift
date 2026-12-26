import CloudKit
import XCTest
@testable import Nastart

@MainActor
private final class MockPhotoSyncDatabase: CloudSyncDatabase {
    private var records: [String: CKRecord] = [:]

    func fetch(_ id: CKRecord.ID) async throws -> CKRecord? {
        records[id.recordName]?.copy() as? CKRecord
    }

    func store(_ record: CKRecord) async throws {
        records[record.recordID.recordName] = record.copy() as? CKRecord
    }
}

@MainActor
final class PhotoAlbumTests: XCTestCase {
    private func makeTempStorageURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("photo-album-test-\(UUID().uuidString).json")
    }

    func testPlusFeaturePhotoIntelligenceGating() {
        let suiteName = "nastart.photo.entitlement.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let entitlement = EntitlementStore(defaults: defaults)
        entitlement.isDebugPlusOverrideEnabled = false
        XCTAssertFalse(entitlement.canUse(.photoIntelligence))

        entitlement.isDebugPlusOverrideEnabled = true
        XCTAssertTrue(entitlement.canUse(.photoIntelligence))
    }

    func testTimelineGroupingOrdersByDayDescending() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 15))!
        let todayMorning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 9))!
        let yesterdayNoon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12))!
        let earlierDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8))!

        let items = [
            PhotoAssetItem(sourceID: "s1", sourceKind: .dsm, path: "/photo/old.jpg", name: "old.jpg", size: 100, modifiedAt: earlierDay),
            PhotoAssetItem(sourceID: "s1", sourceKind: .dsm, path: "/photo/today.jpg", name: "today.jpg", size: 200, modifiedAt: todayMorning),
            PhotoAssetItem(sourceID: "s1", sourceKind: .dsm, path: "/photo/yest.jpg", name: "yest.jpg", size: 150, modifiedAt: yesterdayNoon)
        ]

        let sections = PhotoTimelineSection.group(items, calendar: calendar, now: now)
        XCTAssertEqual(sections.count, 3)
        XCTAssertEqual(sections[0].title, "今天")
        XCTAssertEqual(sections[0].items.map(\.name), ["today.jpg"])
        XCTAssertEqual(sections[1].title, "昨天")
        XCTAssertEqual(sections[1].items.map(\.name), ["yest.jpg"])
        XCTAssertEqual(sections[2].items.map(\.name), ["old.jpg"])
    }

    func testFaceClusteringNamingAndMerging() {
        var clusters: [String: PhotoFaceCluster] = [:]
        var faces: [String: PhotoFaceObservationRecord] = [:]
        let box = PhotoNormalizedRect(x: 0.1, y: 0.1, width: 0.3, height: 0.3)

        let c1 = PhotoFaceClusteringEngine.assignFace(
            observationID: "p1#f0",
            photoID: "p1",
            boundingBox: box,
            rawVector: [1, 0, 0, 0],
            into: &clusters,
            faces: &faces
        )
        let c1Again = PhotoFaceClusteringEngine.assignFace(
            observationID: "p2#f0",
            photoID: "p2",
            boundingBox: box,
            rawVector: [0.98, 0.05, 0, 0],
            into: &clusters,
            faces: &faces
        )
        let c2 = PhotoFaceClusteringEngine.assignFace(
            observationID: "p3#f0",
            photoID: "p3",
            boundingBox: box,
            rawVector: [0, 1, 0, 0],
            into: &clusters,
            faces: &faces
        )

        XCTAssertEqual(c1, c1Again)
        XCTAssertNotEqual(c1, c2)
        XCTAssertEqual(clusters[c1]?.photoCount, 2)
        XCTAssertEqual(clusters[c2]?.photoCount, 1)

        PhotoFaceClusteringEngine.renameCluster(id: c1, name: "小明", in: &clusters)
        XCTAssertEqual(clusters[c1]?.trimmedName, "小明")

        let merged = PhotoFaceClusteringEngine.mergeClusters(
            sourceID: c2,
            into: c1,
            clusters: &clusters,
            faces: &faces
        )
        XCTAssertTrue(merged)
        XCTAssertTrue(clusters[c2]?.isDeleted == true)
        XCTAssertEqual(clusters[c1]?.photoCount, 3)
        XCTAssertEqual(faces["p3#f0"]?.clusterID, c1)
    }

    func testFreeVsPlusSearchFiltering() {
        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        let now = Date()
        let photo = PhotoAssetItem(
            sourceID: "dsm:1",
            sourceKind: .dsm,
            path: "/photo/IMG_1024.jpg",
            name: "IMG_1024.jpg",
            size: 1024,
            modifiedAt: now
        )
        let analysis = PhotoVisionAnalysisResult(
            ocrText: "发票金额 299 元 咖啡馆",
            sceneLabels: ["海滩", "日落"],
            faces: [
                PhotoDetectedFace(
                    boundingBox: PhotoNormalizedRect(x: 0.2, y: 0.2, width: 0.2, height: 0.2),
                    featureVector: [1, 0, 0]
                )
            ],
            takenAt: now
        )
        store.applyVisionResult(analysis, for: photo, now: now)

        let suiteName = "nastart.photo.search.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let entitlement = EntitlementStore(defaults: defaults)
        entitlement.isDebugPlusOverrideEnabled = true
        if let firstCluster = store.activeClusters.first {
            store.renameCluster(id: firstCluster.id, name: "林女士", entitlementStore: entitlement)
        }

        // Free tier matches filename only, not OCR / scene / person.
        store.searchQuery = "海滩"
        XCTAssertTrue(store.filteredPhotos(from: [photo], hasPlus: false).isEmpty)
        XCTAssertEqual(store.filteredPhotos(from: [photo], hasPlus: true).count, 1)

        store.searchQuery = "咖啡馆"
        XCTAssertTrue(store.filteredPhotos(from: [photo], hasPlus: false).isEmpty)
        XCTAssertEqual(store.filteredPhotos(from: [photo], hasPlus: true).count, 1)

        store.searchQuery = "林女士"
        XCTAssertTrue(store.filteredPhotos(from: [photo], hasPlus: false).isEmpty)
        XCTAssertEqual(store.filteredPhotos(from: [photo], hasPlus: true).count, 1)

        store.searchQuery = "IMG_1024"
        XCTAssertEqual(store.filteredPhotos(from: [photo], hasPlus: false).count, 1)
    }

    func testPhotoIndexSyncPayloadMergeAndCloudSyncStoreSync() async throws {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = Date(timeIntervalSince1970: 1_700_000_500)
        let box = PhotoNormalizedRect(x: 0.1, y: 0.1, width: 0.2, height: 0.2)

        var local = PhotoIndexSyncPayload(
            schemaVersion: 1,
            updatedAt: t1,
            records: [
                "p1": PhotoIntelligenceRecord(
                    photoID: "p1",
                    ocrText: "本地票据",
                    sceneLabels: ["室内"],
                    faceIDs: ["p1#f0"],
                    indexedAt: t1,
                    contentModifiedAt: t1
                )
            ],
            faces: [
                "p1#f0": PhotoFaceObservationRecord(
                    id: "p1#f0",
                    photoID: "p1",
                    boundingBox: box,
                    featureVector: [1, 0],
                    clusterID: "c1"
                )
            ],
            clusters: [
                "c1": PhotoFaceCluster(
                    id: "c1",
                    name: nil,
                    representativePhotoID: "p1",
                    representativeBox: box,
                    centroid: [1, 0],
                    faceIDs: ["p1#f0"],
                    photoIDs: ["p1"],
                    updatedAt: t1,
                    isDeleted: false
                )
            ]
        )

        let remote = PhotoIndexSyncPayload(
            schemaVersion: 1,
            updatedAt: t2,
            records: [
                "p2": PhotoIntelligenceRecord(
                    photoID: "p2",
                    ocrText: "远端菜单",
                    sceneLabels: ["美食"],
                    faceIDs: [],
                    indexedAt: t2,
                    contentModifiedAt: t2
                )
            ],
            faces: [:],
            clusters: [
                "c1": PhotoFaceCluster(
                    id: "c1",
                    name: "远端命名",
                    representativePhotoID: "p1",
                    representativeBox: box,
                    centroid: [1, 0],
                    faceIDs: ["p1#f0"],
                    photoIDs: ["p1"],
                    updatedAt: t2,
                    isDeleted: false
                )
            ]
        )

        let merged = local.merging(with: remote)
        XCTAssertEqual(merged.records.count, 2)
        XCTAssertEqual(merged.clusters["c1"]?.trimmedName, "远端命名")

        // Round-trip via CloudSyncStore.syncPhotoIndex with MockPhotoSyncDatabase
        let db = MockPhotoSyncDatabase()
        let suiteA = "nastart.photo.sync.a.\(UUID().uuidString)"
        let suiteB = "nastart.photo.sync.b.\(UUID().uuidString)"
        let defaultsA = UserDefaults(suiteName: suiteA)!
        let defaultsB = UserDefaults(suiteName: suiteB)!
        defer {
            defaultsA.removePersistentDomain(forName: suiteA)
            defaultsB.removePersistentDomain(forName: suiteB)
        }

        let syncA = CloudSyncStore(defaults: defaultsA, database: db)
        syncA.isEnabled = true
        let uploadResult = await syncA.syncPhotoIndex(
            readLocal: { remote },
            applyRemote: { _ in }
        )
        if case .failure(let error) = uploadResult {
            XCTFail("Expected upload success, got error: \(error)")
        }

        let syncB = CloudSyncStore(defaults: defaultsB, database: db)
        syncB.isEnabled = true
        let downloadResult = await syncB.syncPhotoIndex(
            readLocal: { local },
            applyRemote: { updated in local = updated }
        )
        if case .failure(let error) = downloadResult {
            XCTFail("Expected download success, got error: \(error)")
        }

        XCTAssertEqual(local.records.count, 2)
        XCTAssertEqual(local.clusters["c1"]?.trimmedName, "远端命名")
    }

    func testTimelineGroupingMonthYearAndLocationSummary() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 15))!
        let dec14 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
        let dec10 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 10))!
        let oct05 = calendar.date(from: DateComponents(year: 2025, month: 10, day: 5, hour: 10))!

        let items = [
            PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/a.jpg", name: "a.jpg", size: 100, modifiedAt: dec14, locationText: "朝阳区"),
            PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/b.jpg", name: "b.jpg", size: 100, modifiedAt: dec10, locationText: "南关区"),
            PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/c.jpg", name: "c.jpg", size: 100, modifiedAt: oct05, locationText: "浦东新区")
        ]

        let monthSections = PhotoTimelineSection.group(items, granularity: .month, calendar: calendar, now: now)
        XCTAssertEqual(monthSections.count, 2)
        XCTAssertEqual(monthSections[0].items.count, 2)
        XCTAssertEqual(monthSections[0].locationSummary, "朝阳区, 南关区")
        XCTAssertEqual(monthSections[1].items.count, 1)
        XCTAssertEqual(monthSections[1].locationSummary, "浦东新区")

        let yearSections = PhotoTimelineSection.group(items, granularity: .year, calendar: calendar, now: now)
        XCTAssertEqual(yearSections.count, 2)
        XCTAssertEqual(yearSections[0].items.count, 2)
        XCTAssertEqual(yearSections[1].items.count, 1)
    }

    func testSynologyPhotoSpaceMetadataAndFallbacks() {
        XCTAssertEqual(SynologyPhotoSpace.personal.browseItemAPI, "SYNO.Foto.Browse.Item")
        XCTAssertEqual(SynologyPhotoSpace.personal.browseFolderAPI, "SYNO.Foto.Browse.Folder")
        XCTAssertEqual(SynologyPhotoSpace.personal.thumbnailAPI, "SYNO.Foto.Thumbnail")
        XCTAssertEqual(SynologyPhotoSpace.personal.defaultFileStationRoot, "/home/Photos")

        XCTAssertEqual(SynologyPhotoSpace.shared.browseItemAPI, "SYNO.FotoTeam.Browse.Item")
        XCTAssertEqual(SynologyPhotoSpace.shared.browseFolderAPI, "SYNO.FotoTeam.Browse.Folder")
        XCTAssertEqual(SynologyPhotoSpace.shared.thumbnailAPI, "SYNO.FotoTeam.Thumbnail")
        XCTAssertEqual(SynologyPhotoSpace.shared.defaultFileStationRoot, "/photo")

        let serverID = UUID()
        let apiSource = PhotoSourceDescriptor.synologyPhotos(
            serverID: serverID,
            space: .personal,
            serverTitle: "DS918+",
            subtitle: "192.168.1.2",
            usesAPI: true
        )
        XCTAssertTrue(apiSource.usesSynologyPhotosAPI)
        XCTAssertEqual(apiSource.kind, .synologyPhotosPersonal)
        XCTAssertEqual(apiSource.rootPath, "/")

        let fallbackSource = PhotoSourceDescriptor.synologyPhotos(
            serverID: serverID,
            space: .shared,
            serverTitle: "DS918+",
            subtitle: "192.168.1.2",
            usesAPI: false
        )
        XCTAssertFalse(fallbackSource.usesSynologyPhotosAPI)
        XCTAssertEqual(fallbackSource.kind, .synologyPhotosShared)
        XCTAssertEqual(fallbackSource.rootPath, "/photo")
    }

    func testLocationYearRecentFiltersAndClearAll() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let d2026 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let d2025 = calendar.date(from: DateComponents(year: 2025, month: 6, day: 1))!

        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        let photos = [
            PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/1.jpg", name: "1.jpg", size: 100, modifiedAt: d2026, locationText: "朝阳区"),
            PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/2.jpg", name: "2.jpg", size: 100, modifiedAt: d2025, locationText: "海淀区")
        ]
        store.timelinePhotos = photos

        XCTAssertEqual(store.locationGroups.count, 2)
        XCTAssertFalse(store.hasActiveFilter)

        store.selectedLocationFilter = "朝阳区"
        XCTAssertTrue(store.hasActiveFilter)
        XCTAssertEqual(store.filteredPhotos(from: photos, hasPlus: false, calendar: calendar).map(\.name), ["1.jpg"])

        store.selectedLocationFilter = nil
        store.selectedYearFilter = 2025
        XCTAssertEqual(store.filteredPhotos(from: photos, hasPlus: false, calendar: calendar).map(\.name), ["2.jpg"])

        store.clearAllFilters()
        XCTAssertFalse(store.hasActiveFilter)
        XCTAssertEqual(store.filteredPhotos(from: photos, hasPlus: false, calendar: calendar).count, 2)
    }

    func testFaceClustersIsolatedAcrossSpaces() {
        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        let serverID = UUID()
        let personalSource = PhotoSourceDescriptor.synologyPhotos(
            serverID: serverID,
            space: .personal,
            serverTitle: "DS918+",
            subtitle: "192.168.1.2",
            usesAPI: true
        )
        let sharedSource = PhotoSourceDescriptor.synologyPhotos(
            serverID: serverID,
            space: .shared,
            serverTitle: "DS918+",
            subtitle: "192.168.1.2",
            usesAPI: true
        )

        let now = Date()
        let pPersonal = PhotoAssetItem(
            sourceID: personalSource.id,
            sourceKind: .synologyPhotosPersonal,
            path: "/home/Photos/1/a.jpg",
            name: "a.jpg",
            size: 100,
            modifiedAt: now
        )
        let pShared = PhotoAssetItem(
            sourceID: sharedSource.id,
            sourceKind: .synologyPhotosShared,
            path: "/photo/1/b.jpg",
            name: "b.jpg",
            size: 100,
            modifiedAt: now
        )
        let sameFace = PhotoDetectedFace(
            boundingBox: PhotoNormalizedRect(x: 0.2, y: 0.2, width: 0.3, height: 0.3),
            featureVector: [1, 0, 0, 0]
        )
        store.applyVisionResult(
            PhotoVisionAnalysisResult(ocrText: "", sceneLabels: ["cat"], faces: [sameFace], takenAt: now),
            for: pPersonal,
            now: now
        )
        store.applyVisionResult(
            PhotoVisionAnalysisResult(ocrText: "", sceneLabels: ["dog"], faces: [sameFace], takenAt: now),
            for: pShared,
            now: now
        )

        // Two distinct clusters must exist (no cross-space interference)
        XCTAssertEqual(store.indexPayload.activeClusters.count, 2)

        store.selectedSource = personalSource
        XCTAssertEqual(store.activeClusters.count, 1)
        XCTAssertEqual(store.indexedPhotoCount, 1)
        XCTAssertEqual(store.topSceneLabels(isChinese: true).map(\.label), ["猫"])

        store.selectedSource = sharedSource
        XCTAssertEqual(store.activeClusters.count, 1)
        XCTAssertEqual(store.indexedPhotoCount, 1)
        XCTAssertEqual(store.topSceneLabels(isChinese: true).map(\.label), ["狗"])
    }

    func testLocalizedSceneLabelsFollowAppLanguageAndDeduplicate() {
        let raw = ["cat", "adult cat", "feline", "猫", "document", "文档", "screenshot", "structure", "material"]
        let zh = PhotoVisionIndexer.localizedDisplayLabels(from: raw, isChinese: true)
        XCTAssertEqual(zh, ["猫", "文档", "截图"])

        let en = PhotoVisionIndexer.localizedDisplayLabels(from: raw, isChinese: false)
        XCTAssertFalse(en.contains("猫"))
        XCTAssertFalse(en.contains("文档"))
        XCTAssertTrue(en.contains("cat"))
        XCTAssertTrue(en.contains("screenshot"))
    }

    func testCloudSyncPhotoIndexReturnsFriendlyErrorWhenDisabled() async {
        let db = MockPhotoSyncDatabase()
        let suite = "nastart.photo.sync.disabled.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let syncStore = CloudSyncStore(defaults: defaults, database: db)
        syncStore.isEnabled = false
        let result = await syncStore.syncPhotoIndex(
            readLocal: { .empty },
            applyRemote: { _ in }
        )
        switch result {
        case .success:
            XCTFail("Expected failure when iCloud sync is disabled")
        case .failure(let error):
            XCTAssertFalse(error is CancellationError)
            XCTAssertTrue(error.localizedDescription.contains("iCloud"))
        }
    }

    func testSynologyServerPeopleMetadataAndVisionFaceFiltering() {
        XCTAssertEqual(SynologyPhotoSpace.personal.browsePersonAPI, "SYNO.Foto.Browse.Person")
        XCTAssertEqual(SynologyPhotoSpace.shared.browsePersonAPI, "SYNO.FotoTeam.Browse.Person")

        let person = SynologyPersonItem(
            sourceID: "s1",
            personID: 42,
            space: .personal,
            name: "  张三  ",
            itemCount: 18,
            cacheKey: "42_abc",
            coverID: 100
        )
        XCTAssertEqual(person.id, "syno-person:s1::42")
        XCTAssertEqual(person.trimmedName, "张三")

        XCTAssertTrue(PhotoVisionIndexer.shouldSkipFaceDetection(forRawSceneConfidences: ["screenshot": 0.45]))
        XCTAssertTrue(PhotoVisionIndexer.shouldSkipFaceDetection(forRawSceneConfidences: ["anime": 0.30]))
        XCTAssertFalse(PhotoVisionIndexer.shouldSkipFaceDetection(forRawSceneConfidences: ["portrait": 0.90, "outdoor": 0.80]))

        XCTAssertTrue(PhotoVisionIndexer.isAcceptableFaceBox(CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.2), captureQuality: 0.65))
        XCTAssertFalse(PhotoVisionIndexer.isAcceptableFaceBox(CGRect(x: 0.2, y: 0.2, width: 0.03, height: 0.03), captureQuality: 0.8))
        XCTAssertFalse(PhotoVisionIndexer.isAcceptableFaceBox(CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.2), captureQuality: 0.12))
    }

    func testUnindexedPhotoCountAndShareFilenameSanitization() {
        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        let now = Date()
        let p1 = PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/1.heic", name: "1.heic", size: 100, modifiedAt: now)
        let p2 = PhotoAssetItem(sourceID: "s1", sourceKind: .synologyPhotosPersonal, path: "/2.jpg", name: "2.jpg", size: 100, modifiedAt: now)
        store.timelinePhotos = [p1, p2]
        XCTAssertEqual(store.unindexedPhotoCount, 2)

        store.applyVisionResult(
            PhotoVisionAnalysisResult(ocrText: "", sceneLabels: ["cat"], faces: [], takenAt: now),
            for: p1,
            now: now
        )
        XCTAssertEqual(store.unindexedPhotoCount, 1)

        XCTAssertEqual(PhotoAlbumStore.sanitizedShareFilename("IMG_2026:12/19.HEIC"), "19.HEIC")
        XCTAssertEqual(PhotoAlbumStore.sanitizedShareFilename("  "), "photo.jpg")
    }

    func testAdaptiveOCRAndStableIndexKeyReuseAcrossServerReadd() {
        XCTAssertTrue(PhotoVisionIndexer.prefersAccurateOCR(forRawSceneConfidences: ["document": 0.40]))
        XCTAssertTrue(PhotoVisionIndexer.prefersAccurateOCR(forRawSceneConfidences: ["screenshot": 0.35]))
        XCTAssertFalse(PhotoVisionIndexer.prefersAccurateOCR(forRawSceneConfidences: ["outdoor": 0.90, "cat": 0.85]))

        let oldServerID = UUID()
        let newServerID = UUID()
        let oldSourceID = "syno-photos:personal:\(oldServerID.uuidString)"
        let newSourceID = "syno-photos:personal:\(newServerID.uuidString)"
        let now = Date()

        let oldPhoto = PhotoAssetItem(
            sourceID: oldSourceID,
            sourceKind: .synologyPhotosPersonal,
            path: "/home/Photos/2026/IMG_001.HEIC",
            name: "IMG_001.HEIC",
            size: 1024,
            modifiedAt: now
        )
        let newPhoto = PhotoAssetItem(
            sourceID: newSourceID,
            sourceKind: .synologyPhotosPersonal,
            path: "/home/Photos/2026/IMG_001.HEIC",
            name: "IMG_001.HEIC",
            size: 1024,
            modifiedAt: now
        )
        XCTAssertEqual(
            PhotoAssetItem.stableRecordKey(fromPhotoID: oldPhoto.id),
            PhotoAssetItem.stableRecordKey(fromPhotoID: newPhoto.id)
        )

        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        store.applyVisionResult(
            PhotoVisionAnalysisResult(ocrText: "发票 88 元", sceneLabels: ["document"], faces: [], takenAt: now),
            for: oldPhoto,
            now: now
        )
        store.timelinePhotos = [newPhoto]
        XCTAssertEqual(store.unindexedPhotoCount, 0)
        XCTAssertEqual(store.indexedPhotoCount, 1)
        XCTAssertEqual(store.existingRecord(for: newPhoto)?.ocrText, "发票 88 元")
        XCTAssertEqual(store.displaySceneLabels(for: newPhoto.id, isChinese: true), ["文档"])
    }

    func testStableKeyLookupPreservesSceneLabelsAndPeopleAfterServerReadd() {
        let oldServerID = UUID()
        let newServerID = UUID()
        let oldSourceID = "syno-photos:personal:\(oldServerID.uuidString)"
        let newSourceID = "syno-photos:personal:\(newServerID.uuidString)"
        let now = Date()

        let oldPhoto = PhotoAssetItem(
            sourceID: oldSourceID,
            sourceKind: .synologyPhotosPersonal,
            path: "/home/Photos/2026/PORTRAIT.HEIC",
            name: "PORTRAIT.HEIC",
            size: 2048,
            modifiedAt: now
        )
        let newPhoto = PhotoAssetItem(
            sourceID: newSourceID,
            sourceKind: .synologyPhotosPersonal,
            path: "/home/Photos/2026/PORTRAIT.HEIC",
            name: "PORTRAIT.HEIC",
            size: 2048,
            modifiedAt: now
        )

        let store = PhotoAlbumStore(storageURL: makeTempStorageURL())
        let face = PhotoDetectedFace(
            boundingBox: PhotoNormalizedRect(x: 0.25, y: 0.25, width: 0.2, height: 0.2),
            featureVector: [1, 0, 0, 0]
        )
        store.applyVisionResult(
            PhotoVisionAnalysisResult(ocrText: "", sceneLabels: ["cat", "portrait"], faces: [face], takenAt: now),
            for: oldPhoto,
            now: now
        )

        let suiteName = "nastart.photo.stable.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let entitlement = EntitlementStore(defaults: defaults)
        entitlement.isDebugPlusOverrideEnabled = true

        if let cluster = store.indexPayload.activeClusters.first {
            store.renameCluster(id: cluster.id, name: "小李", entitlementStore: entitlement)
        }

        XCTAssertEqual(store.displaySceneLabels(for: newPhoto.id, isChinese: true), ["猫", "人像"])
        XCTAssertEqual(store.clusters(for: newPhoto.id).compactMap(\.trimmedName), ["小李"])

        store.searchQuery = "小李"
        XCTAssertEqual(store.filteredPhotos(from: [newPhoto], hasPlus: true).count, 1)
    }

    func testPhotoIndexMergePreservesClusterNamesAndTombstones() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = Date(timeIntervalSince1970: 1_700_000_500)
        let box = PhotoNormalizedRect(x: 0.1, y: 0.1, width: 0.2, height: 0.2)

        let local = PhotoIndexSyncPayload(
            schemaVersion: 1,
            updatedAt: t1,
            records: [:],
            faces: [:],
            clusters: [
                "c1": PhotoFaceCluster(
                    id: "c1",
                    name: "本地名称",
                    representativePhotoID: "p1",
                    representativeBox: box,
                    centroid: [1, 0],
                    faceIDs: ["f1"],
                    photoIDs: ["p1"],
                    updatedAt: t1,
                    isDeleted: false
                ),
                "c2": PhotoFaceCluster(
                    id: "c2",
                    name: "旧人物",
                    representativePhotoID: "p2",
                    representativeBox: box,
                    centroid: [0, 1],
                    faceIDs: ["f2"],
                    photoIDs: ["p2"],
                    updatedAt: t1,
                    isDeleted: false
                )
            ]
        )

        let remote = PhotoIndexSyncPayload(
            schemaVersion: 1,
            updatedAt: t2,
            records: [:],
            faces: [:],
            clusters: [
                "c1": PhotoFaceCluster(
                    id: "c1",
                    name: nil,
                    representativePhotoID: "p1",
                    representativeBox: box,
                    centroid: [1, 0],
                    faceIDs: ["f1"],
                    photoIDs: ["p1"],
                    updatedAt: t2,
                    isDeleted: false
                ),
                "c2": PhotoFaceCluster(
                    id: "c2",
                    name: nil,
                    representativePhotoID: "p2",
                    representativeBox: box,
                    centroid: [0, 1],
                    faceIDs: [],
                    photoIDs: [],
                    updatedAt: t2,
                    isDeleted: true
                )
            ]
        )

        let merged = local.merging(with: remote)
        XCTAssertEqual(merged.clusters["c1"]?.trimmedName, "本地名称")
        XCTAssertEqual(merged.clusters["c2"]?.isDeleted, true)
        XCTAssertEqual(merged.activeClusters.map(\.id), ["c1"])
    }
}
