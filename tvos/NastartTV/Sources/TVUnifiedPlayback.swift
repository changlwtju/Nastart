import SwiftUI
import AVKit
import Combine
import KSPlayer
import NetworkMedia
import CryptoKit
import OSLog

/// Numeric playback evidence from the paired console or the App data container.
final class TVPlaybackEvidence: @unchecked Sendable {
    static let shared = TVPlaybackEvidence()
    static let filename = "NastartPlaybackEvidence.log"
    private let queue = DispatchQueue(label: "nastart.tv.playback-evidence", qos: .utility)
    private var lines: [(text: String, priority: Bool)] = []
    private var lastWrite: TimeInterval = 0

    func record(session: UUID, event: String, numbers: [String: Double] = [:], immediate: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        let fields = numbers.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
        let line = (["session=\(session.uuidString.prefix(8))", "uptime=\(now)", event] + fields).joined(separator: " ")
        if immediate { Logger(subsystem: "com.changliwen.nastart", category: "playback").notice("\(line, privacy: .public)") }
        queue.async {
            if self.lines.count >= 480 {
                self.lines.remove(at: self.lines.firstIndex { !$0.priority } ?? 0)
            }
            self.lines.append((line, immediate))
            guard immediate || now - self.lastWrite >= 2 else { return }
            do {
                let cache = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask,
                                                       appropriateFor: nil, create: true)
                try self.lines.map(\.text).joined(separator: "\n").write(
                    to: cache.appendingPathComponent(Self.filename), atomically: true, encoding: .utf8)
                self.lastWrite = now
            } catch {
                Logger(subsystem: "com.changliwen.nastart", category: "playback").error("playbackEvidenceWriteFailed")
            }
        }
    }
}

struct TVExternalSubtitleTrack: Hashable {
    let title: String
    let url: URL
}

/// Start the deadline at route installation and renew it only on actual
/// supply or while the viewer has paused. AV readiness itself can be stalled.
struct TVTranscodeStartupDeadline {
    static let noSupplySeconds: TimeInterval = 26
    static let retryNegotiationSeconds: TimeInterval = 12
    private var lastActivity: TimeInterval
    private var startupBegan: TimeInterval

    init(installedAt: TimeInterval) {
        lastActivity = installedAt
        startupBegan = installedAt
    }

    mutating func expired(now: TimeInterval, wantsPlayback: Bool, receivedSupply: Bool) -> Bool {
        guard wantsPlayback else {
            lastActivity = now
            startupBegan = now
            return false
        }
        if receivedSupply { lastActivity = now }
        return now - lastActivity >= Self.noSupplySeconds || now - startupBegan >= 45
    }
}

/// Source adapters provide locations and server hooks; they never choose a decoder.
@MainActor struct TVPlaybackSourceAdapter {
    struct Resource {
        let url: URL
        let origin: URL?
        let kind: PlaybackSourceKind
        var contentKind: PlaybackContentKind = .video
        var fileExtensionOverride: String? = nil
        let identity: String
        var start: Double = 0
        var duration: Double? = nil
        var bytes: Int64? = nil
        var resumeKey: String? = nil
        var serverRoute: TVPlaybackRoute? = nil
        var externalSubtitles: [TVExternalSubtitleTrack] = []
        var savedAudioTrackID: Int? = nil
        var savedSubtitleChoice: Int? = nil
        var serverSubtitleIndex: Int? = nil
        var weakLinkRendition = false
        var contentDynamicRangeHint: String? = nil
        var chapters: [PlaybackChapter] = []
        var report: ((String, Double, Bool) async -> Void)? = nil
        var release: (() async -> Void)? = nil
    }
    let title: String
    let subtitle: String?
    let load: () async throws -> Resource
    var compatibility: ((Double) async throws -> Resource)? = nil
    var weakLinkTranscode: ((Double, TVSourceSelection?) async throws -> Resource)? = nil
    var tracks: ((TVSourceSelection, Double) async throws -> Resource)? = nil
    var playbackFailureMessage: (() -> String?)? = nil

    init(
        title: String,
        subtitle: String? = nil,
        load: @escaping () async throws -> Resource,
        compatibility: ((Double) async throws -> Resource)? = nil,
        weakLinkTranscode: ((Double, TVSourceSelection?) async throws -> Resource)? = nil,
        tracks: ((TVSourceSelection, Double) async throws -> Resource)? = nil,
        playbackFailureMessage: (() -> String?)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.load = load
        self.compatibility = compatibility
        self.weakLinkTranscode = weakLinkTranscode
        self.tracks = tracks
        self.playbackFailureMessage = playbackFailureMessage
    }

    private static func prepareISOIfNeeded(url: URL, isISO: Bool) async throws -> ISOPlaybackPreparation? {
        guard isISO else { return nil }
        return try await ISOPlaybackAdapter.prepare(sourceURL: url, allowsSelfSignedCertificates: false)
    }

    static func file(client: TVDSMClient, file: TVNASFile, subtitleFiles: [TVNASFile] = []) -> Self {
        let value = Data((client.server.absoluteString + "|" + (client.account?.user ?? "") + "|" + file.path).utf8)
        let bookmark = "tv.playback.resume." + SHA256.hash(data: value).map { String(format: "%02x", $0) }.joined()
        let key = LocalPlaybackResumeStore.key(server: client.server, account: client.account?.user ?? "",
            path: file.path, byteLength: file.additional?.size,
            modifiedAt: file.additional?.time?.mtime.map(Date.init(timeIntervalSince1970:)))
        return Self(title: file.name, load: {
            let saved = LocalPlaybackResumeStore.shared.entry(for: key)
            let external = subtitleFiles.compactMap { sidecar -> TVExternalSubtitleTrack? in
                guard let url = try? client.mediaURL(path: sidecar.path) else { return nil }
                return TVExternalSubtitleTrack(title: sidecar.name, url: url)
            }
            let rawURL = try client.mediaURL(path: file.path)
            let isISO = (file.name as NSString).pathExtension.caseInsensitiveCompare("iso") == .orderedSame
            let iso = try await prepareISOIfNeeded(url: rawURL, isISO: isISO)
            return Resource(url: iso?.playbackURL ?? rawURL, origin: client.server,
                kind: .dsmFile, contentKind: iso == nil ? .video : .discImage,
                fileExtensionOverride: iso?.fileExtension, identity: file.path,
                start: saved?.positionSeconds ?? max(0, UserDefaults.standard.double(forKey: bookmark)),
                duration: saved?.durationSeconds, bytes: iso?.byteCount ?? file.additional?.size, resumeKey: key,
                externalSubtitles: external,
                savedAudioTrackID: saved?.audioTrackID,
                savedSubtitleChoice: saved?.tvSubtitleSelection,
                release: iso.map { prepared in { ISOPlaybackAdapter.release(prepared.playbackURL) } })
        })
    }

    static func network(_ source: NetworkMediaPlaybackSource) -> Self {
        let key = "network-file:" + source.stableID
        return Self(title: source.title, load: {
            guard let url = source.playbackURL else { throw TVClientError.noPlayableSource }
            let saved = LocalPlaybackResumeStore.shared.entry(for: key)
            let isISO = source.fileExtension.caseInsensitiveCompare("iso") == .orderedSame
            let iso = try await prepareISOIfNeeded(url: url, isISO: isISO)
            return Resource(url: iso?.playbackURL ?? url, origin: source.originURL,
                kind: .webDAVFile, contentKind: iso == nil ? .video : .discImage,
                fileExtensionOverride: iso?.fileExtension, identity: source.stableID,
                start: source.startsFromBeginning ? 0 : saved?.positionSeconds ?? 0,
                duration: saved?.durationSeconds,
                bytes: iso?.byteCount ?? source.byteCount, resumeKey: key,
                savedAudioTrackID: saved?.audioTrackID,
                savedSubtitleChoice: saved?.tvSubtitleSelection,
                release: iso.map { prepared in { ISOPlaybackAdapter.release(prepared.playbackURL) } })
        }, playbackFailureMessage: { source.playbackFailureMessage })
    }

    static func jellyfin(client: TVJellyfinClient, item: TVMediaItem, resume: Bool,
                         prepareISO: @escaping (URL) async throws -> ISOPlaybackPreparation = {
                             try await ISOPlaybackAdapter.prepare(sourceURL: $0, allowsSelfSignedCertificates: false)
                         }) -> Self {
        let key = "jellyfin:" + LocalPlaybackResumeStore.key(server: client.server,
            account: client.userID ?? "", path: item.Id, byteLength: nil, modifiedAt: nil)
        func resource(_ route: TVPlaybackRoute, start: Double, iso: ISOPlaybackPreparation? = nil,
                      weakLinkRendition: Bool = false) -> Resource {
            let saved = LocalPlaybackResumeStore.shared.entry(for: key)
            return Resource(url: iso?.playbackURL ?? route.url, origin: client.server, kind: .jellyfin,
                contentKind: iso == nil ? .video : .discImage,
                fileExtensionOverride: iso?.fileExtension,
                identity: item.Id,
                start: start, duration: item.RunTimeTicks.map { Double($0) / 10_000_000 },
                bytes: iso?.byteCount, resumeKey: key,
                serverRoute: route,
                savedSubtitleChoice: saved?.tvSubtitleSelection,
                serverSubtitleIndex: route.playMethod == "DirectPlay" ? route.subtitleIndex : nil,
                weakLinkRendition: weakLinkRendition,
                contentDynamicRangeHint: item.videoDynamicRangeHint,
                chapters: item.playbackChapters,
                report: { event, seconds, paused in
                    try? await client.report(event, itemID: item.Id, route: route, seconds: seconds, paused: paused)
                }, release: {
                    if let iso { ISOPlaybackAdapter.release(iso.playbackURL) }
                    if let id = route.playSessionID { try? await client.stopEncoding(id) }
                })
        }
        func restoreServerSubtitle(_ route: TVPlaybackRoute) async throws -> TVPlaybackRoute {
            guard route.playMethod == "Transcode",
                  let saved = LocalPlaybackResumeStore.shared.entry(for: key)?.tvSubtitleSelection,
                  saved != route.subtitleIndex else { return route }
            let selection = TVSourceSelection(sourceID: route.sourceID, audioIndex: route.audioIndex,
                subtitleIndex: saved)
            guard route.tracks.contains(where: { $0.kind == "Subtitle" }),
                  selection.isValid(in: route) else { return route }
            do {
                let restored = try await client.prepare(item.Id, isAudio: item.isAudio, selection: selection)
                if let id = route.playSessionID, id != restored.playSessionID { try? await client.stopEncoding(id) }
                return restored
            } catch is CancellationError {
                if let id = route.playSessionID { try? await client.stopEncoding(id) }
                throw CancellationError()
            } catch TVClientError.http(let status) where status == 401 || status == 407 {
                throw TVClientError.http(status)
            } catch {
                return route
            }
        }
        return Self(title: item.Name, load: {
            let start = resume ? item.resumeSeconds : 0
            let route: TVPlaybackRoute
            do {
                route = try await client.prepare(item.Id, isAudio: item.isAudio, originalStream: true, allowDiscImage: true,
                    discImageHints: item.MediaSources ?? [])
            } catch TVClientError.http(let status) where status == 401 || status == 407 {
                throw TVClientError.http(status)
            } catch {
                try Task.checkCancellation()
                if error is CancellationError { throw error }
                if item.isDiscImage { throw ISOPlaybackError.invalidResponse }
                let compatible = try await client.prepare(item.Id, isAudio: item.isAudio)
                return resource(try await restoreServerSubtitle(compatible), start: start)
            }
            guard route.playMethod == "DirectPlay", route.url.pathExtension.caseInsensitiveCompare("iso") == .orderedSame else {
                return resource(try await restoreServerSubtitle(route), start: start)
            }
            do {
                let iso = try await prepareISO(route.url)
                return resource(route, start: start, iso: iso)
            } catch {
                if let id = route.playSessionID { try? await client.stopEncoding(id) }
                try Task.checkCancellation()
                if error is CancellationError { throw error }
                throw (error as? ISOPlaybackError) ?? .invalidResponse
            }
        }, compatibility: { seconds in
            let compatible = try await client.prepare(item.Id, isAudio: item.isAudio)
            return resource(try await restoreServerSubtitle(compatible), start: seconds)
        }, weakLinkTranscode: { seconds, selection in
            let route = try await client.prepare(item.Id, isAudio: item.isAudio, selection: selection,
                weakLinkBitrate: 12_000_000)
            return resource(route, start: seconds, weakLinkRendition: true)
        }, tracks: { selection, seconds in
            resource(try await client.prepare(item.Id, isAudio: item.isAudio, selection: selection), start: seconds)
        })
    }

    static func embyResumeKey(session: EmbySession, itemID: String) -> String {
        "emby:" + LocalPlaybackResumeStore.key(
            server: session.endpoint,
            account: session.userID,
            path: session.serverID + "/" + itemID,
            byteLength: nil,
            modifiedAt: nil
        )
    }

    static func emby(
        client: EmbyClient,
        session: EmbySession,
        item: EmbyMediaEntry,
        resume: Bool,
        transcodeOnly: Bool = false
    ) -> Self {
        let resumeKey = embyResumeKey(session: session, itemID: item.id)
        func buildResource(detail: EmbyMediaEntry, start: Double, forceTranscode: Bool) async throws -> Resource {
            let route = try await client.playback(session, itemID: detail.id, transcodeOnly: forceTranscode)
            let saved = LocalPlaybackResumeStore.shared.entry(for: resumeKey)
            return Resource(
                url: route.url,
                origin: session.endpoint,
                kind: .emby,
                identity: detail.id,
                start: start,
                duration: detail.duration,
                resumeKey: resumeKey,
                savedAudioTrackID: saved?.audioTrackID,
                savedSubtitleChoice: saved?.tvSubtitleSelection,
                serverSubtitleIndex: route.defaultSubtitleStreamIndex,
                chapters: detail.playbackChapters,
                report: { event, seconds, paused in
                    let ticks = Int(max(0, seconds.isFinite ? seconds : 0) * 10_000_000)
                    switch event {
                    case "Playing":
                        try? await client.report(.start(positionTicks: ticks), session: session, itemID: detail.id, playback: route)
                    case "Playing/Stopped":
                        try? await client.report(.stop(positionTicks: ticks, failed: false), session: session, itemID: detail.id, playback: route)
                    default:
                        try? await client.report(.progress(positionTicks: ticks, paused: paused), session: session, itemID: detail.id, playback: route)
                    }
                },
                release: {
                    try? await client.stopTranscoding(route, session: session)
                }
            )
        }
        return Self(
            title: item.Name,
            load: {
                let detail = try await client.detail(session, itemID: item.id)
                let saved = LocalPlaybackResumeStore.shared.entry(for: resumeKey)
                let ticks = EmbyResumePosition.ticks(
                    for: detail,
                    localPosition: saved?.positionSeconds,
                    localUpdatedAt: saved?.updatedAt
                )
                let start = resume ? Double(ticks) / 10_000_000 : 0
                return try await buildResource(detail: detail, start: start, forceTranscode: transcodeOnly)
            },
            compatibility: { seconds in
                let detail = try await client.detail(session, itemID: item.id)
                return try await buildResource(detail: detail, start: seconds, forceTranscode: true)
            }
        )
    }

    static func plex(
        client: PlexClient,
        session: PlexServerSession,
        item: PlexMediaItem,
        resume: Bool,
        transcodeOnly: Bool = false
    ) -> Self {
        let resumeKey = "plex:" + LocalPlaybackResumeStore.key(
            server: session.endpoint,
            account: session.username ?? session.clientIdentifier,
            path: session.serverID + "/" + item.ratingKey,
            byteLength: nil,
            modifiedAt: nil
        )
        func buildResource(item detail: PlexMediaItem, start: Double, forceTranscode: Bool) throws -> Resource {
            let route = try client.playback(session, item: detail, transcodeOnly: forceTranscode)
            let durationMs = detail.durationMs ?? Int((detail.durationSeconds ?? 0) * 1000)
            let saved = LocalPlaybackResumeStore.shared.entry(for: resumeKey)
            return Resource(
                url: route.url,
                origin: session.endpoint,
                kind: .plex,
                identity: detail.ratingKey,
                start: start,
                duration: detail.durationSeconds,
                resumeKey: resumeKey,
                savedAudioTrackID: saved?.audioTrackID,
                savedSubtitleChoice: saved?.tvSubtitleSelection,
                serverSubtitleIndex: route.method == .directPlay ? route.subtitleStreams.first(where: \.selected)?.index : nil,
                chapters: detail.playbackChapters,
                report: { event, seconds, paused in
                    let state: PlexTimelineState
                    switch event {
                    case "stopped", "Playing/Stopped": state = .stopped
                    default: state = paused ? .paused : .playing
                    }
                    try? await client.reportTimeline(
                        session,
                        ratingKey: detail.ratingKey,
                        state: state,
                        timeMs: Int(max(0, seconds) * 1000),
                        durationMs: durationMs
                    )
                },
                release: {
                    if route.method == .hlsTranscode {
                        await client.stopTranscode(session, playSessionID: route.playSessionID)
                    }
                }
            )
        }
        return Self(
            title: item.title,
            load: {
                let full = try await client.metadata(session, ratingKey: item.ratingKey)
                let saved = LocalPlaybackResumeStore.shared.entry(for: resumeKey)
                let resolvedSeconds = PlexResumePosition.seconds(
                    for: full,
                    localPosition: saved?.positionSeconds,
                    localUpdatedAt: saved?.updatedAt
                )
                let start = resume ? (resolvedSeconds ?? 0) : 0
                return try buildResource(item: full, start: start, forceTranscode: transcodeOnly)
            },
            compatibility: { seconds in
                let full = try await client.metadata(session, ratingKey: item.ratingKey)
                return try buildResource(item: full, start: seconds, forceTranscode: true)
            }
        )
    }
}

/// The TV adapter uses the exact mobile planning/coordinator sources. The two
/// renderers below only translate platform controls; no entry-specific policy lives here.
@MainActor struct TVVideoPlaybackQueueItem: Identifiable, OrderedPlaybackQueueItem {
    let id: UUID
    let stableID: String
    let title: String
    let subtitle: String?
    let seasonNumber: Int?
    let episodeNumber: Int?
    let adapter: TVPlaybackSourceAdapter

    init(
        id: UUID = UUID(),
        stableID: String,
        title: String,
        subtitle: String? = nil,
        seasonNumber: Int? = nil,
        episodeNumber: Int? = nil,
        adapter: TVPlaybackSourceAdapter
    ) {
        self.id = id
        self.stableID = stableID
        self.title = title
        self.subtitle = subtitle
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.adapter = adapter
    }
}

struct TVVideoQueueRow: Identifiable, Equatable {
    let id: UUID
    let title: String
    let subtitle: String?
    let seasonNumber: Int?
    let episodeNumber: Int?
    let isCurrent: Bool

    init(
        id: UUID,
        title: String,
        subtitle: String? = nil,
        seasonNumber: Int? = nil,
        episodeNumber: Int? = nil,
        isCurrent: Bool
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.isCurrent = isCurrent
    }
}

@MainActor final class TVUnifiedPlaybackSession: ObservableObject {
    @Published private(set) var plan: PlaybackPlan?
    @Published private(set) var loading = true
    @Published private(set) var error: String?
    @Published private(set) var switching = false
    @Published private(set) var title: String
    let controls = TVUnifiedPlaybackControls()
    private var queue: OrderedPlaybackQueue<TVVideoPlaybackQueueItem>
    private var source: TVPlaybackSourceAdapter
    private let lifetime = PlaybackSessionLifetime<TVPlaybackSourceAdapter.Resource> { item in
        await item.release?()
    }
    private var resource: TVPlaybackSourceAdapter.Resource? { lifetime.current }
    private var core: PlaybackSessionCoordinator?
    private var stopped = false
    private var usedCompatibility = false
    private var replacement: Task<Void, Never>?
    private var timer: AnyCancellable?
    private var reportTask: Task<Void, Never>?
    private var lastReport = -Double.infinity
    private var lastResumeSave = -Double.infinity
    private var reportedStart = false
    private var status: NSKeyValueObservation?
    private var startupDeadline: TVTranscodeStartupDeadline?
    private var startupRetryUsed = false
    private var startupSupplyBytes: Int64 = 0
    private var startupReserveEnd: Double = 0
    private var startupSeekCompleted = false
    private var startupSeekGeneration = 0
    init(source: TVPlaybackSourceAdapter) {
        let initialItem = TVVideoPlaybackQueueItem(
            stableID: source.title,
            title: source.title,
            subtitle: source.subtitle,
            adapter: source
        )
        self.queue = OrderedPlaybackQueue(requests: [initialItem], startingIndex: 0)
        self.source = source
        self.title = source.title
        bindQueueControls()
    }
    init(items: [TVVideoPlaybackQueueItem], startingIndex: Int = 0) {
        var resolvedItems = items
        if resolvedItems.isEmpty {
            let emptyAdapter = TVPlaybackSourceAdapter(title: "", load: { throw TVClientError.noPlayableSource })
            resolvedItems = [TVVideoPlaybackQueueItem(stableID: "empty", title: "", adapter: emptyAdapter)]
        }
        let initialQueue = OrderedPlaybackQueue(requests: resolvedItems, startingIndex: startingIndex)
        let activeItem = initialQueue.current ?? resolvedItems[0]
        self.queue = initialQueue
        self.source = activeItem.adapter
        self.title = activeItem.title
        bindQueueControls()
    }

    private func bindQueueControls() {
        controls.onPreviousItem = { [weak self] in self?.previousItem() }
        controls.onNextItem = { [weak self] in self?.nextItem() }
        controls.onSelectQueueItem = { [weak self] id in self?.selectQueueItem(id: id) }
        controls.onCycleRepeatMode = { [weak self] in self?.cycleRepeatMode() }
        controls.onToggleShuffle = { [weak self] in self?.toggleShuffle() }
        controls.onPlaybackCompleted = { [weak self] in self?.handlePlaybackCompleted() }
        publishQueueState()
    }

    private func publishQueueState() {
        let currentID = queue.current?.id
        let rows = queue.playbackOrder.map { item in
            TVVideoQueueRow(
                id: item.id,
                title: item.title,
                subtitle: item.subtitle ?? item.adapter.subtitle,
                seasonNumber: item.seasonNumber,
                episodeNumber: item.episodeNumber,
                isCurrent: item.id == currentID
            )
        }
        controls.updateQueueState(
            rows: rows,
            canGoPrevious: queue.canGoPrevious,
            canGoNext: queue.canGoNext,
            repeatMode: queue.repeatMode,
            shuffleEnabled: queue.shuffleEnabled
        )
    }

    func prepare() async {
        guard !stopped, let ticket = lifetime.beginInitial() else { return }
        let targetSource = source
        do {
            let next = try await targetSource.load()
            try await install(next, ticket: ticket)
        } catch {
            guard lifetime.fail(ticket), !stopped, !Task.isCancelled else { return }
            self.error = (error is ISOPlaybackError ? "无法读取 ISO 原盘，请检查原文件和来源的范围读取支持。" : nil)
                ?? targetSource.playbackFailureMessage?() ?? "无法准备播放，请返回后重试。"
            loading = false
        }
    }

    private func install(_ next: TVPlaybackSourceAdapter.Resource,
                         ticket: PlaybackSessionLifetime<TVPlaybackSourceAdapter.Resource>.Ticket,
                         handoff: PlaybackHandoffBoundary? = nil,
                         preservingPlaybackIntent: Bool = true) async throws {
        guard lifetime.isCurrent(ticket), !Task.isCancelled,
              handoff?.allowsReplacement(seekGeneration: controls.seekGeneration) != false else {
            await lifetime.discard(next); throw CancellationError()
        }
        let connection = PlaybackConnectionContext.make(url: next.origin)
        let networkClass: PlaybackNetworkClass = MediaLiveNetworkPolicy.shared.allowsClipPreview ? .wifi : .unknown
        let intent = PlaybackIntent(sourceKind: next.kind, contentKind: next.contentKind,
            itemIdentity: PlaybackItemIdentity(sourceKind: next.kind, stablePath: next.identity),
            displayTitle: source.title, directURL: next.url, preferredStartTime: next.start,
            connectionContext: connection,
            networkContext: PlaybackNetworkContext(networkClass: networkClass))
        let extHint: String = {
            if let override = next.fileExtensionOverride, !override.isEmpty { return override }
            let urlExt = next.url.pathExtension
            if !urlExt.isEmpty && urlExt.lowercased() != "cgi" { return urlExt }
            return URL(fileURLWithPath: next.identity).pathExtension
        }()
        let resolver = URLPlaybackSourceResolver(sourceKind: next.kind, originURL: next.origin, fileExtensionHint: extHint,
            byteLength: next.bytes, duration: next.duration)
        let coordinator = PlaybackSessionCoordinator(resolver: resolver)
        let prepared: PlaybackSessionStartupResult
        do { prepared = try await coordinator.prepare(intent) }
        catch { await lifetime.discard(next); throw error }
        guard !stopped, !Task.isCancelled, lifetime.isCurrent(ticket),
              handoff?.allowsReplacement(seekGeneration: controls.seekGeneration) != false else {
            await lifetime.discard(next); throw CancellationError()
        }
        let old = resource
        let runtime: TVUnifiedPlaybackControls.Snapshot?
        if old == nil {
            runtime = nil
        } else if preservingPlaybackIntent {
            runtime = controls.snapshot
        } else {
            let current = controls.snapshot
            runtime = TVUnifiedPlaybackControls.Snapshot(
                playing: true,
                muted: current.muted,
                rate: current.rate,
                pictureMode: current.pictureMode
            )
        }
        if let old {
            saveProgress(old, force: true)
        }
        // The resource may have been prepared before the outgoing progress
        // write. A same-item renderer replacement keeps the live user choice.
        let subtitleChoice = old?.resumeKey == next.resumeKey && next.resumeKey != nil
            ? controls.subtitleChoice ?? next.savedSubtitleChoice : next.savedSubtitleChoice
        let retiring = retireCurrent()
        controls.stop(); status = nil
        guard lifetime.commit(next, for: ticket, retiring: retiring) else {
            await lifetime.discard(next); throw CancellationError()
        }
        core = coordinator; plan = prepared.plan
        if next.weakLinkRendition { usedCompatibility = true }
        loading = true; error = nil; reportedStart = false; lastReport = -Double.infinity
        reportTask = nil
        controls.configure(prepared.plan, source: next, restoring: runtime, subtitleChoice: subtitleChoice)
        startupDeadline = next.weakLinkRendition
            ? TVTranscodeStartupDeadline(installedAt: ProcessInfo.processInfo.systemUptime) : nil
        startupSupplyBytes = 0
        startupReserveEnd = 0
        startupSeekCompleted = false
        startupSeekGeneration = controls.seekGeneration
        if next.weakLinkRendition {
            controls.record("weakLinkTranscodeInstalled", numbers: [
                "startSeconds": next.start, "wantsPlayback": controls.av.wantsPlayback ? 1 : 0,
                "subtitleSelected": subtitleChoice.map { $0 >= 0 ? 1 : 0 } ?? -1
            ], immediate: true)
        }
        controls.onFailure = { [weak self] in self?.fallback() }
        controls.onReady = { [weak self] in self?.loading = false }
        controls.av.onSelectSource = { [weak self] selection in self?.select(selection) }
        if let player = controls.player, let item = player.currentItem {
            let initialSeekGeneration = controls.seekGeneration
            status = item.observe(\.status, options: [.initial, .new]) { [weak self, weak player] item, _ in
                Task { @MainActor [weak self, weak player] in
                    guard let self, let player, !self.stopped, self.lifetime.isCurrent(ticket),
                          self.controls.player === player, player.currentItem === item else { return }
                    if item.status == .failed { self.fallback() }
                    else if item.status == .readyToPlay, next.weakLinkRendition {
                        if self.startupSeekCompleted, !self.controls.av.wantsPlayback { self.loading = false }
                    } else if item.status == .readyToPlay,
                            self.controls.seekGeneration == initialSeekGeneration {
                        if next.start > 0 {
                            let done = await player.seek(to: CMTime(seconds: next.start, preferredTimescale: 600),
                                toleranceBefore: .zero, toleranceAfter: .zero)
                            guard done, !self.stopped, self.lifetime.isCurrent(ticket),
                                  self.controls.seekGeneration == initialSeekGeneration else { return }
                        }
                        self.controls.av.restorePlaybackIntent(); self.loading = false
                    }
                }
            }
            if next.weakLinkRendition {
                let target = CMTime(seconds: next.start, preferredTimescale: 600)
                controls.record("weakLinkTranscodeInitialSeekQueued", immediate: true)
                // Queue before readyToPlay. Waiting for readiness can leave AV
                // preparing segment zero or awaiting the first seek indefinitely.
                player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak player] done in
                    Task { @MainActor [weak self, weak player] in
                        guard let self, let player, !self.stopped, self.lifetime.isCurrent(ticket),
                              self.controls.player === player, player.currentItem === item,
                              self.controls.seekGeneration == initialSeekGeneration else { return }
                        self.controls.record("weakLinkTranscodeInitialSeekCompleted",
                            numbers: ["completed": done ? 1 : 0], immediate: true)
                        if done {
                            self.startupSeekCompleted = true
                            self.controls.av.restorePlaybackIntent()
                            if item.status == .readyToPlay, !self.controls.av.wantsPlayback { self.loading = false }
                        } else if item.status == .failed {
                            self.fallback()
                        }
                    }
                }
            }
        }
        if timer == nil {
            timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect().sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.sample() }
            }
        }
    }

    private var attemptedWeakLinkTranscode = false

    private func adjustForWeakLink() {
        let weakEvidence = controls.sampleNetworkReserve()
        guard let weakEvidence, let route = resource?.serverRoute, route.playMethod == "DirectPlay",
              resource?.contentKind == .video, !attemptedWeakLinkTranscode, !switching,
              !lifetime.hasPendingOperation, let load = source.weakLinkTranscode else { return }
        attemptedWeakLinkTranscode = true
        controls.record("weakLinkTranscodeRequested", numbers: weakEvidence, immediate: true)
        let position = max(controls.seconds, plan?.timeline.startTime ?? 0)
        let selection = controls.subtitleChoice.flatMap { choice -> TVSourceSelection? in
            let candidate = TVSourceSelection(sourceID: route.sourceID, audioIndex: nil, subtitleIndex: choice)
            return candidate.isValid(in: route) ? candidate : nil
        }
        replace(showsSwitchNotice: false, reportsFailure: false, trigger: .weakLink) {
            try await load(position, selection)
        }
    }

    private func sample() {
        guard !stopped, let active = resource else { return }
        adjustForWeakLink()
        guard monitorTranscodeStartup() else { return }
        let passedStart = controls.seconds > (plan?.timeline.startTime ?? 0)
        if passedStart && !active.weakLinkRendition { loading = false }
        guard !loading, error == nil else { return }
        if !reportedStart { reportedStart = true; report("Playing") }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastReport >= 10 { lastReport = now; report("Playing/Progress") }
        if let resource { saveProgress(resource) }
    }
    /// True while the current renderer can continue to publish progress.
    private func monitorTranscodeStartup() -> Bool {
        guard var deadline = startupDeadline, !lifetime.hasPendingOperation,
              let player = controls.player, let item = player.currentItem else { return true }
        let position = player.currentTime().seconds
        let userMoved = controls.seekGeneration != startupSeekGeneration
        let start = plan?.timeline.startTime ?? 0
        let advancing = item.status == .readyToPlay && player.timeControlStatus == .playing
            && (userMoved || position > start + 0.25)
        if advancing {
            startupDeadline = nil
            loading = false
            return true
        }
        let access = item.accessLog()?.events ?? []
        let bytes = access.reduce(Int64(0)) { $0 + max($1.numberOfBytesTransferred, 0) }
        let requests = access.reduce(0) { $0 + max($1.numberOfMediaRequests, 0) }
        let reserveEnd = item.loadedTimeRanges.map { $0.timeRangeValue.end.seconds }.filter(\.isFinite).max() ?? 0
        let supplied = bytes > startupSupplyBytes || reserveEnd > startupReserveEnd + 0.25
        if startupSupplyBytes == 0 && startupReserveEnd == 0 && supplied {
            controls.record("weakLinkTranscodeFirstSupply", numbers: [
                "bytes": Double(bytes), "mediaRequests": Double(requests), "loadedEndSeconds": reserveEnd
            ], immediate: true)
        }
        startupSupplyBytes = max(startupSupplyBytes, bytes)
        startupReserveEnd = max(startupReserveEnd, reserveEnd)
        let expired = deadline.expired(now: ProcessInfo.processInfo.systemUptime,
            wantsPlayback: controls.av.wantsPlayback, receivedSupply: supplied)
        startupDeadline = deadline
        guard expired else { return true }
        recoverTranscodeStartup(player: player, item: item, reason: "weakLinkTranscodeStartupTimeout")
        return false
    }

    private func recoverTranscodeStartup(player: AVPlayer, item: AVPlayerItem, reason: String) {
        let access = item.accessLog()?.events ?? []
        let requests = access.reduce(0) { $0 + max($1.numberOfMediaRequests, 0) }
        let statuses = item.errorLog()?.events.map(\.errorStatusCode) ?? []
        let response = statuses.last(where: { $0 == 401 || $0 == 407 }) ?? statuses.last ?? 0
        controls.record(reason, numbers: [
            "mediaRequests": Double(requests), "bytes": Double(startupSupplyBytes),
            "loadedEndSeconds": startupReserveEnd, "itemStatus": Double(item.status.rawValue),
            "timeControlStatus": Double(player.timeControlStatus.rawValue),
            "initialSeekCompleted": startupSeekCompleted ? 1 : 0, "responseStatus": Double(response)
        ], immediate: true)
        startupDeadline = nil
        let authorized = response != 401 && response != 407
        let start = controls.seekGeneration == startupSeekGeneration
            ? plan?.timeline.startTime ?? 0 : controls.av.runtimeSnapshot.seconds
        player.pause()
        player.replaceCurrentItem(with: nil)
        if authorized, controls.av.wantsPlayback, !startupRetryUsed, let load = source.weakLinkTranscode,
           let route = resource?.serverRoute {
            startupRetryUsed = true
            let selection = TVSourceSelection(sourceID: route.sourceID, audioIndex: route.audioIndex,
                subtitleIndex: controls.subtitleChoice ?? route.subtitleIndex)
            loading = true
            controls.record("weakLinkTranscodeStartupRetry", immediate: true)
            replace(showsSwitchNotice: false, trigger: .startupTimeout) {
                try await load(start, selection.isValid(in: route) ? selection : nil)
            }
        } else {
            loading = false
            error = source.playbackFailureMessage?() ?? "转码未能继续，请返回后重试。"
            controls.record("weakLinkTranscodeStartupStopped", immediate: true)
        }
    }

    private func saveProgress(_ resource: TVPlaybackSourceAdapter.Resource, force: Bool = false) {
        guard let key = resource.resumeKey, !loading else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard force || now - lastResumeSave >= 5 else { return }
        lastResumeSave = now
        _ = LocalPlaybackResumeStore.shared.save(key: key, position: controls.seconds,
            duration: controls.duration, audioTrackID: controls.selectedAudio >= 0 ? controls.selectedAudio : nil,
            subtitleTrackID: controls.subtitleChoice.flatMap { $0 >= 0 ? $0 : nil },
            subtitlesDisabled: controls.subtitleChoice.map { $0 < 0 },
            explicitTVSubtitleChoice: controls.subtitleChoice.map { _ in true })
    }
    private func report(_ event: String) {
        guard let resource else { return }
        let previous = reportTask, seconds = controls.seconds, paused = !controls.playing
        reportTask = Task { await previous?.value; await resource.report?(event, seconds, paused) }
    }
    private func fallback() {
        if startupDeadline != nil, let player = controls.player, let item = player.currentItem {
            recoverTranscodeStartup(player: player, item: item, reason: "weakLinkTranscodeStartupFailed")
            return
        }
        if resource?.contentKind == .discImage {
            error = "ISO 原盘播放失败，请返回后重试。"; loading = false; return
        }
        guard !stopped, !usedCompatibility, let load = source.compatibility else {
            if resource?.weakLinkRendition == true { controls.record("weakLinkTranscodePlaybackFailed", immediate: true) }
            error = source.playbackFailureMessage?() ?? "播放失败，请返回后重试。"; loading = false; return
        }
        usedCompatibility = true
        replace { [controls] in try await load(controls.seconds) }
    }
    private func select(_ selection: TVSourceSelection) {
        if resource?.weakLinkRendition == true, let load = source.weakLinkTranscode, !stopped {
            let waitingAtStart = startupDeadline != nil && controls.seekGeneration == startupSeekGeneration
            let position = waitingAtStart ? plan?.timeline.startTime ?? controls.seconds : controls.seconds
            replace(trigger: .trackSelection) { try await load(position, selection) }
            return
        }
        guard let load = source.tracks, !stopped else { return }
        replace { [controls] in try await load(selection, controls.seconds) }
    }
    private enum ReplacementTrigger: Double {
        case user = 0, weakLink = 1, trackSelection = 2, startupTimeout = 3
    }

    private func replace(
        preservingPlaybackIntent: Bool = true,
        showsSwitchNotice: Bool = true,
        reportsFailure: Bool = true,
        trigger: ReplacementTrigger = .user,
        _ load: @escaping () async throws -> TVPlaybackSourceAdapter.Resource
    ) {
        guard let ticket = lifetime.beginReplacement() else { return }
        let handoff = PlaybackHandoffBoundary(seekGeneration: controls.seekGeneration)
        replacement?.cancel(); switching = showsSwitchNotice
        let retryTimeout = trigger == .startupTimeout ? Task { [weak self] in
            do { try await Task.sleep(for: .seconds(TVTranscodeStartupDeadline.retryNegotiationSeconds)) }
            catch { return }
            guard let self, !self.stopped, self.lifetime.fail(ticket) else { return }
            self.replacement?.cancel()
            self.loading = false
            self.error = "转码重试超时，请返回后重试。"
            self.controls.record("weakLinkTranscodeRetryTimeout", immediate: true)
        } : nil
        replacement = Task { [weak self] in
            guard let self else { return }
            defer {
                retryTimeout?.cancel()
                if self.lifetime.isCurrent(ticket) || !self.lifetime.hasPendingOperation {
                    self.switching = false
                }
            }
            do {
                guard handoff.allowsReplacement(seekGeneration: self.controls.seekGeneration) else {
                    self.lifetime.fail(ticket); return
                }
                let next = try await load()
                if next.weakLinkRendition {
                    self.controls.record("weakLinkTranscodeNegotiated", numbers: [
                        "requestedCeilingBps": 12_000_000, "trigger": trigger.rawValue
                    ], immediate: true)
                }
                try await self.install(
                    next,
                    ticket: ticket,
                    handoff: handoff,
                    preservingPlaybackIntent: preservingPlaybackIntent
                )
            } catch {
                guard self.lifetime.fail(ticket), !Task.isCancelled, !self.stopped else { return }
                guard !(error is CancellationError) else { return }
                if reportsFailure {
                    self.loading = false
                    self.error = "切换未完成，请返回后重试。"
                } else {
                    self.controls.record("weakLinkTranscodeUnavailable", immediate: true)
                }
            }
        }
    }

    func previousItem() {
        guard !stopped else { return }
        switch queue.previousAction(elapsedSeconds: controls.seconds) {
        case .restartCurrent:
            controls.replayFromBeginning()
        case .previous:
            if let target = queue.retreat() {
                transition(to: target)
            }
        case .unavailable:
            if controls.seconds > 3 {
                controls.replayFromBeginning()
            }
        }
    }

    func nextItem() {
        guard !stopped, let target = queue.advance(afterPlaybackEnded: false) else { return }
        transition(to: target)
    }

    func selectQueueItem(id: UUID) {
        guard !stopped else { return }
        if queue.current?.id == id {
            controls.replayFromBeginning()
            return
        }
        guard let target = queue.select(id: id) else { return }
        transition(to: target)
    }

    func cycleRepeatMode() {
        queue.repeatMode = queue.repeatMode.nextMode
        publishQueueState()
    }

    func toggleShuffle() {
        queue.setShuffleEnabled(!queue.shuffleEnabled)
        publishQueueState()
    }

    private func handlePlaybackCompleted() {
        guard !stopped else { return }
        if PlaybackSleepTimer.shared.handleCurrentItemCompleted() {
            controls.pauseForSleepTimer()
            if let resource { saveProgress(resource, force: true) }
            return
        }
        if queue.repeatMode == .one {
            controls.replayFromBeginning()
            return
        }
        if let target = queue.advance(afterPlaybackEnded: true) {
            transition(to: target)
        } else if let resource {
            saveProgress(resource, force: true)
        }
    }

    private func transition(to target: TVVideoPlaybackQueueItem) {
        guard !stopped else { return }
        if let resource { saveProgress(resource, force: true) }
        source = target.adapter
        title = target.title
        usedCompatibility = false
        error = nil
        loading = true
        lastResumeSave = -Double.infinity
        publishQueueState()
        attemptedWeakLinkTranscode = false
        startupRetryUsed = false
        startupDeadline = nil
        replace(preservingPlaybackIntent: false, showsSwitchNotice: false) {
            try await target.adapter.load()
        }
    }
    /// Capture the outgoing route and clock before detaching its renderer.
    /// The shared lifetime serializes this barrier before source release.
    private func retireCurrent() -> @MainActor (TVPlaybackSourceAdapter.Resource) async -> Void {
        let previous = reportTask, seconds = controls.seconds, started = reportedStart
        let coordinator = core, oldPlan = plan
        return { old in
            await previous?.value
            if started { await old.report?("Playing/Stopped", seconds, true) }
            if let coordinator, let oldPlan { await coordinator.finishPlayback(plan: oldPlan) }
        }
    }
    func stop() {
        guard !stopped else { return }
        stopped = true
        replacement?.cancel(); replacement = nil
        timer?.cancel(); timer = nil; status = nil
        // The state and ownership transition happens immediately. Schedule
        // render detachment after SwiftUI can process the cover dismissal.
        controls.record("stopScheduled", immediate: true)
        DispatchQueue.main.async { [self] in
            controls.record("stopBegin", immediate: true)
            if let resource { saveProgress(resource, force: true) }
            let retiring = retireCurrent()
            controls.stop()
            lifetime.close(retiring: retiring)
            reportTask = nil; core = nil; plan = nil; switching = false
            controls.record("stopUIComplete", immediate: true)
        }
    }
}

@MainActor final class TVUnifiedPlaybackControls: ObservableObject, TVPlaybackControlling {
    let ks = TVKSPlaybackControls()
    let av = TVPlayerControlsModel()
    private(set) var options = KSOptions()
    private(set) var subtitleChoice: Int?
    private(set) var player: AVPlayer?
    private(set) var engine = PlaybackEngineCandidate.ksPlayer
    private var currentPlan: PlaybackPlan?
    private var contentDynamicRangeHint: String?
    @Published private(set) var hdrPreferences = TVHDRPreferences.load()
    @Published private(set) var resolvedHDRMode: TVResolvedHDRMode = .sdr
    @Published private(set) var queueRows: [TVVideoQueueRow] = []
    @Published private(set) var canGoPreviousItem = false
    @Published private(set) var canGoNextItem = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var shuffleEnabled = false
    var onFailure: (() -> Void)?
    var onReady: (() -> Void)?
    var onPlaybackCompleted: (() -> Void)?
    var onPreviousItem: (() -> Void)?
    var onNextItem: (() -> Void)?
    var onSelectQueueItem: ((UUID) -> Void)?
    var onCycleRepeatMode: (() -> Void)?
    var onToggleShuffle: (() -> Void)?
    struct Snapshot {
        let playing: Bool
        let muted: Bool
        let rate: Float
        let pictureMode: VideoPictureMode
    }
    var snapshot: Snapshot {
        let wantsPlayback = engine == .ksPlayer ? ks.coordinator.playerLayer?.wantsPlayback ?? ks.playing
            : av.wantsPlayback
        return Snapshot(playing: wantsPlayback, muted: muted, rate: rate, pictureMode: pictureMode)
    }
    private var subscriptions = Set<AnyCancellable>()
    init() {
        ks.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &subscriptions)
        av.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &subscriptions)
    }
    private var active: any TVPlaybackControlling { engine == .ksPlayer ? ks : av }
    var seconds: Double { active.seconds }
    var duration: Double { active.duration }
    var playing: Bool { active.playing }
    var muted: Bool { active.muted }
    var rate: Float { active.rate }
    var audio: [TVPlayerControlsModel.Track] { active.audio }
    var subtitles: [TVPlayerControlsModel.Track] { active.subtitles }
    var selectedAudio: Int { active.selectedAudio }
    var selectedSubtitle: Int { active.selectedSubtitle }
    var renditionChromeGeneration: Int { isTranscode ? evidenceRouteGeneration : 0 }
    var chapters: [PlaybackChapter] { active.chapters }
    var seekGeneration: Int { active.seekGeneration }
    var canDisableSubtitles: Bool { active.canDisableSubtitles }
    var subtitlePreferences: TVSubtitlePreferences { ks.subtitlePreferences }
    var deviceSupportsHDR: Bool { AVPlayer.eligibleForHDRPlayback }
    var supportsSubtitlePreferences: Bool { engine == .ksPlayer }
    var supportsHDRPreferences: Bool { engine == .ksPlayer }
    var pictureMode: VideoPictureMode {
        get { active.pictureMode }
        set { if engine == .ksPlayer { ks.pictureMode = newValue } else { av.pictureMode = newValue } }
    }
    var fillsScreen: Bool {
        get { pictureMode == .fill }
        set { pictureMode = newValue ? .fill : .fit }
    }
    private let evidenceID = UUID()
    private var readAhead = KSReadAheadConfiguration()
    private var weakLink = PlaybackTVWeakLink()
    private var lastSupplySample: (uptime: Double, bytes: Int64, position: Double, seek: Int)?
    private var lastBufferState: Bool?
    private var adaptNetworkReserve = false
    private var observesNetworkSupply = false
    private var isTranscode = false
    private var renditionReported = false
    private var lastPeriodicSupply: TimeInterval = -.infinity
    private var evidenceRouteGeneration = 0
    private var baseBufferLimit: TimeInterval = 16
    private var initialPosition: TimeInterval = 0

    func record(_ event: String, numbers: [String: Double] = [:], immediate: Bool = false) {
        var fields = numbers
        fields["routeGeneration"] = Double(evidenceRouteGeneration)
        TVPlaybackEvidence.shared.record(session: evidenceID, event: event, numbers: fields, immediate: immediate)
    }

    func sampleNetworkReserve() -> [String: Double]? {
        guard observesNetworkSupply else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        if engine != .ksPlayer {
            sampleAVNetwork(now: now)
            return nil
        }
        guard let layer = ks.coordinator.playerLayer, let info = layer.player.dynamicInfo,
              layer.wantsPlayback else {
            lastSupplySample = nil
            weakLink = PlaybackTVWeakLink()
            return nil
        }
        let position = layer.player.currentPlaybackTime
        let ahead = max(0, layer.player.playableTime - position)
        let bytes = info.bytesRead
        let buffering = layer.state == .buffering || ahead < 0.25
        let previous = lastSupplySample
        let demand = Double(info.videoBitrate) + Double(info.audioBitrate)
        lastSupplySample = (now, bytes, position, ks.seekGeneration)
        let comparable = previous.flatMap { sample in
            sample.seek == ks.seekGeneration && bytes >= sample.bytes && (0.25...2).contains(now - sample.uptime)
                ? sample : nil
        }
        let supply = comparable.map { Double(bytes - $0.bytes) * 8 / (now - $0.uptime) }
        let trigger: PlaybackTVWeakLink.Trigger?
        if adaptNetworkReserve {
            if previous?.seek != ks.seekGeneration || position < initialPosition + 2 {
                weakLink = PlaybackTVWeakLink()
                trigger = nil
            } else {
                trigger = weakLink.sample(now: now, ahead: ahead, buffering: buffering, supply: supply, demand: demand)
            }
            readAhead.update(watermarks: nil,
                bytesPerSecond: PlaybackNetworkReserve.readAheadRate(demand: demand * Double(layer.player.playbackRate), ahead: ahead))
        } else { trigger = nil }
        var fields: [String: Double] = [
            "transcoded": isTranscode ? 1 : 0, "positionSeconds": position, "bufferedAheadSeconds": ahead,
            "supplyBps": supply ?? -1, "demandBps": demand, "bytesRead": Double(bytes),
            "bodyDeltaBytes": comparable.map { Double(bytes - $0.bytes) } ?? -1,
            "reserveLimitSeconds": baseBufferLimit,
            "gateSeconds": layer.options.preferredForwardBufferDuration,
            "width": Double(layer.player.naturalSize.width), "height": Double(layer.player.naturalSize.height)
        ]
        recordSupply(now: now, buffering: buffering, fields: fields)
        guard let trigger else { return nil }
        fields["trigger"] = Double(trigger.rawValue)
        fields["lowReserveSeconds"] = weakLink.lowSeconds
        fields["bufferingSeconds"] = weakLink.bufferingSeconds
        fields["transitionCount"] = Double(weakLink.transitions)
        return fields
    }

    private func sampleAVNetwork(now: TimeInterval) {
        guard let player, let item = player.currentItem, av.wantsPlayback else {
            lastSupplySample = nil
            return
        }
        let position = player.currentTime().seconds
        guard position.isFinite else { return }
        let ahead = PlaybackBufferedReservePolicy.seconds(at: position,
            ranges: item.loadedTimeRanges.map { ($0.timeRangeValue.start.seconds, $0.timeRangeValue.end.seconds) }) ?? 0
        let access = item.accessLog()?.events ?? []
        let bytes = access.isEmpty ? nil : access.reduce(Int64(0)) { $0 + max($1.numberOfBytesTransferred, 0) }
        let previous = lastSupplySample
        let delta = bytes.flatMap { bytes -> Double? in
            guard let previous, previous.seek == av.seekGeneration, bytes >= previous.bytes,
                  (0.25...2).contains(now - previous.uptime) else { return nil }
            return Double(bytes - previous.bytes)
        }
        lastSupplySample = bytes.map { (now, $0, position, av.seekGeneration) }
        let bitrate = access.last?.indicatedBitrate ?? -1
        let videoBitrate = access.last?.averageVideoBitrate ?? -1
        let width = Double(item.presentationSize.width), height = Double(item.presentationSize.height)
        let fields: [String: Double] = [
            "transcoded": isTranscode ? 1 : 0, "positionSeconds": position, "bufferedAheadSeconds": ahead,
            "bodyDeltaBytes": delta ?? -1, "bytesRead": bytes.map(Double.init) ?? -1,
            "supplyBps": delta.flatMap { delta in previous.map { delta * 8 / (now - $0.uptime) } } ?? -1,
            "demandBps": bitrate, "videoBitrateBps": videoBitrate,
            "observedBps": access.last?.observedBitrate ?? -1,
            "width": width, "height": height, "reserveTargetSeconds": item.preferredForwardBufferDuration
        ]
        let buffering = item.status != .readyToPlay || player.timeControlStatus == .waitingToPlayAtSpecifiedRate
        recordSupply(now: now, buffering: buffering, fields: fields)
        if isTranscode, !renditionReported, bitrate > 0, width > 0, height > 0 {
            renditionReported = true
            record("transcodeRenditionObserved", numbers: fields, immediate: true)
        }
    }

    private func recordSupply(now: TimeInterval, buffering: Bool, fields: [String: Double]) {
        let transition = lastBufferState != buffering
        lastBufferState = buffering
        guard transition || now - lastPeriodicSupply >= 2 else { return }
        lastPeriodicSupply = now
        var sample = fields
        sample["buffering"] = buffering ? 1 : 0
        record(transition ? "bufferTransition" : "supplySample", numbers: sample, immediate: transition)
    }

    func configure(_ plan: PlaybackPlan, source: TVPlaybackSourceAdapter.Resource, restoring snapshot: Snapshot? = nil,
                   subtitleChoice: Int? = nil) {
        self.subtitleChoice = subtitleChoice ?? source.savedSubtitleChoice
        let decoderChoice: Int? = self.subtitleChoice.flatMap { choice in
            choice >= 10_000 && choice - 10_000 >= source.externalSubtitles.count ? nil : choice
        }
        options = TVPlaybackKSOptions(subtitleChoice: decoderChoice, serverSubtitleIndex: source.serverSubtitleIndex,
            preferredLanguages: Locale.preferredLanguages)
        engine = plan.enginePolicy
        evidenceRouteGeneration += 1
        lastSupplySample = nil
        lastBufferState = nil
        lastPeriodicSupply = -.infinity
        renditionReported = false
        observesNetworkSupply = source.kind == .jellyfin && source.contentKind == .video
        isTranscode = source.serverRoute?.playMethod == "Transcode"
        currentPlan = plan
        contentDynamicRangeHint = source.contentDynamicRangeHint
        hdrPreferences = TVHDRPreferences.load()
        applyHDRPolicy(to: options)
        if engine == .ksPlayer {
            PlaybackKSOptionsPolicy.apply(plan, to: options)
            weakLink = PlaybackTVWeakLink()
            adaptNetworkReserve = source.kind == .jellyfin && source.contentKind == .video
                && source.serverRoute?.playMethod == "DirectPlay"
            initialPosition = plan.timeline.startTime
            baseBufferLimit = options.maxBufferDuration
            readAhead = KSReadAheadConfiguration()
            options.readAheadWatermarks = adaptNetworkReserve ? readAhead.watermarks : nil
            options.readAheadBytesPerSecond = adaptNetworkReserve ? readAhead.bytesPerSecond : nil
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--tv-seek-trace") {
                options.lastDiagnosticVideoPTS = nil
                let log: (String, [String: String]) -> Void = { event, fields in
                    let fields = fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
                    NSLog("TVSeek \(event) monotonic=\(CACurrentMediaTime()) \(fields)")
                }
                let url = plan.primaryRoute.url
                options.seekDiagnostic = { event, fields in
                    log(event, fields)
                    ISOPlaybackProxy.shared.traceSeekRange(for: url, event: event, fields: fields, log: log)
                }
                let trace = options.seekDiagnostic
                options.videoDecoderSelected = { trace?("decoder", ["mode": $0]) }
                options.pausedSeekPreviewSubmitted = { trace?("previewSubmitted", ["rawPTS": String($0)]) }
            }
            #endif
            applyHDRPolicy(to: options)
            options.startPlayTime = plan.timeline.startTime
            options.startPlayRate = snapshot?.rate ?? plan.intent.playbackRate
            ks.configureDuration(plan.timeline.duration)
            ks.configureChapters(source.chapters)
            ks.configureSubtitles(external: source.externalSubtitles)
            ks.restoreIntent(
                playing: snapshot?.playing ?? true,
                muted: snapshot?.muted ?? false,
                rate: snapshot?.rate ?? plan.intent.playbackRate,
                pictureMode: snapshot?.pictureMode ?? .fit,
                preferredAudioTrackID: source.savedAudioTrackID,
                preferredSubtitleTrackID: self.subtitleChoice.flatMap { $0 >= 0 ? $0 : nil },
                preferredSubtitlesDisabled: self.subtitleChoice == -1,
                usesInitialEmbeddedSelection: true
            )
            ks.onReady = { [weak self] in self?.onReady?() }
            ks.coordinator.onFinish = { [weak self] _, failure in
                if failure != nil {
                    self?.onFailure?()
                } else if let onPlaybackCompleted = self?.onPlaybackCompleted {
                    onPlaybackCompleted()
                } else {
                    _ = PlaybackSleepTimer.shared.handleCurrentItemCompleted()
                }
            }
            ks.start()
        } else {
            let next = AVPlayer(playerItem: AVPlayerItem(url: plan.primaryRoute.url))
            if isTranscode { next.currentItem?.preferredForwardBufferDuration = 5 }
            next.defaultRate = plan.intent.playbackRate
            player = next; av.sourceRoute = source.serverRoute
            av.serverChapters = source.chapters
            av.appliesDefaultSubtitlePolicy = true
            av.preferredAudioTrackID = source.savedAudioTrackID
            av.preferredSubtitleTrackID = self.subtitleChoice.flatMap { $0 >= 0 ? $0 : nil }
            av.preferredSubtitlesDisabled = self.subtitleChoice == -1
            av.onPlaybackEnded = { [weak self] in
                guard let self else { return PlaybackSleepTimer.shared.handleCurrentItemCompleted() }
                if let onPlaybackCompleted = self.onPlaybackCompleted {
                    onPlaybackCompleted()
                    return true
                }
                return PlaybackSleepTimer.shared.handleCurrentItemCompleted()
            }
            av.attach(next, restoring: TVPlayerControlsModel.RuntimeSnapshot(seconds: plan.timeline.startTime,
                wantsPlayback: false, rate: snapshot?.rate ?? plan.intent.playbackRate,
                muted: snapshot?.muted ?? false, revision: 0))
            av.setPlaybackIntent(snapshot?.playing ?? true)
            av.pictureMode = snapshot?.pictureMode ?? .fit
        }
        objectWillChange.send()
    }
    func stop() {
        let id = evidenceID
        if engine == .ksPlayer, ks.coordinator.playerLayer != nil {
            let timeout = DispatchWorkItem {
                TVPlaybackEvidence.shared.record(session: id, event: "decoderCloseTimeout", immediate: true)
            }
            options.mediaItemDidClose = {
                timeout.cancel()
                TVPlaybackEvidence.shared.record(session: id, event: "decoderCloseComplete", immediate: true)
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3, execute: timeout)
        }
        record("resetBegin", immediate: true)
        ks.stop(); player?.pause(); player?.replaceCurrentItem(with: nil)
        record("resetUIComplete", immediate: true)
        options.playerLayerDeinit()
        av.onSelectSource = nil; av.onPlaybackEnded = nil; av.detach(); player = nil; onFailure = nil; onReady = nil
    }
    func updateQueueState(
        rows: [TVVideoQueueRow],
        canGoPrevious: Bool,
        canGoNext: Bool,
        repeatMode: RepeatMode,
        shuffleEnabled: Bool
    ) {
        queueRows = rows
        canGoPreviousItem = canGoPrevious
        canGoNextItem = canGoNext
        self.repeatMode = repeatMode
        self.shuffleEnabled = shuffleEnabled
    }
    func previousItem() { onPreviousItem?() }
    func nextItem() { onNextItem?() }
    func selectQueueItem(id: UUID) { onSelectQueueItem?(id) }
    func cycleRepeatMode() { onCycleRepeatMode?() }
    func toggleShuffle() { onToggleShuffle?() }
    func replayFromBeginning() {
        if engine == .ksPlayer {
            ks.restart()
            if !ks.playing { ks.toggle() }
        } else {
            av.seek(delta: -av.seconds)
            av.startPlayback()
        }
    }
    func toggle() { active.toggle() }
    func toggleMute() { active.toggleMute() }
    func seek(delta: Double) { active.seek(delta: delta) }
    func seek(toSeconds seconds: Double) { active.seek(toSeconds: seconds) }
    func restart() { active.restart() }
    func setRate(_ rate: Float) { active.setRate(rate) }
    func selectAudio(_ index: Int) { active.selectAudio(index) }
    func selectSubtitle(_ index: Int) {
        guard index == -1 || subtitles.contains(where: { $0.id == index }) else { return }
        subtitleChoice = index
        active.selectSubtitle(index)
    }
    func updateSubtitlePreferences(_ next: TVSubtitlePreferences) {
        ks.updateSubtitlePreferences(next)
        objectWillChange.send()
    }
    func updateHDRPreferences(_ next: TVHDRPreferences) {
        hdrPreferences = next
        next.save()
        applyHDRPolicy(to: options)
        objectWillChange.send()
    }
    private func applyHDRPolicy(to options: KSOptions) {
        let resolved = hdrPreferences.resolvedOutputMode(
            contentRangeType: contentDynamicRangeHint,
            deviceSupportsHDR: AVPlayer.eligibleForHDRPlayback
        )
        resolvedHDRMode = resolved
        if hdrPreferences.dynamicRangeMode == .auto, contentDynamicRangeHint == nil {
            options.destinationDynamicRange = nil
            return
        }
        switch resolved {
        case .sdr:
            options.destinationDynamicRange = .sdr
        case .hdr10:
            options.destinationDynamicRange = .hdr10
        case .hlg:
            options.destinationDynamicRange = .hlg
        case .dolbyVision:
            options.destinationDynamicRange = .dolbyVision
        }
    }
}

final class TVPlaybackKSOptions: KSOptions {
    private let subtitleChoice: Int?
    private let serverSubtitleIndex: Int?
    private let preferredLanguages: [String]

    init(subtitleChoice: Int?, serverSubtitleIndex: Int?, preferredLanguages: [String]) {
        self.subtitleChoice = subtitleChoice
        self.serverSubtitleIndex = serverSubtitleIndex
        self.preferredLanguages = preferredLanguages
        super.init()
        autoSelectEmbedSubtitle = false
    }

    static func initialSubtitle(tracks: [PlaybackDefaultSubtitlePolicy.Track], choice: Int?,
                                serverDefault: Int?, preferredLanguages: [String]) -> Int? {
        // A saved sidecar is resolved by the subtitle model, not FFmpeg.
        if let choice, choice == -1 || choice >= 10_000 || tracks.contains(where: { $0.index == choice }) {
            return choice >= 10_000 ? -1 : choice
        }
        return PlaybackDefaultSubtitlePolicy.select(tracks: tracks, serverDefault: serverDefault,
                                                     preferredLanguages: preferredLanguages)
    }

    override func initialEmbeddedSubtitleID(tracks: [FFmpegAssetTrack]) -> Int32? {
        Self.initialSubtitle(tracks: tracks.map {
            .init(index: Int($0.trackID), language: $0.languageCode,
                  isForced: $0.isForcedSubtitle, isDefault: $0.isDefaultSubtitle)
        }, choice: subtitleChoice, serverDefault: serverSubtitleIndex,
           preferredLanguages: preferredLanguages).flatMap(Int32.init(exactly:))
    }
}

struct TVUnifiedPlaybackView: View {
    let close: () -> Void
    @StateObject private var session: TVUnifiedPlaybackSession
    @State private var closing = false
    init(source: TVPlaybackSourceAdapter, close: @escaping () -> Void) {
        self.close = close
        _session = StateObject(wrappedValue: TVUnifiedPlaybackSession(source: source))
    }
    init(items: [TVVideoPlaybackQueueItem], startingIndex: Int = 0, close: @escaping () -> Void) {
        self.close = close
        _session = StateObject(wrappedValue: TVUnifiedPlaybackSession(items: items, startingIndex: startingIndex))
    }
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let plan = session.plan {
                TVPlaybackPresentation(title: session.title, info: "", controls: session.controls,
                    renditionGeneration: session.controls.renditionChromeGeneration, finish: finish) { pictureMode in
                    Group {
                        if plan.enginePolicy == .ksPlayer {
                            KSVideoPlayerSurface(coordinator: session.controls.ks.coordinator,
                                url: plan.primaryRoute.url, options: session.controls.options)
                                .allowsHitTesting(false)
                                .onAppear {
                                    session.controls.ks.coordinator.videoContentMode = pictureMode.ksContentMode
                                }
                                .onChange(of: pictureMode) {
                                    session.controls.ks.coordinator.videoContentMode = $0.ksContentMode
                                }
                        } else if let player = session.controls.player {
                            TVAVVideoSurface(player: player, pictureMode: pictureMode)
                        }
                    }
                }
            }
            if session.loading { ProgressView("正在准备播放").padding(30).background(.black.opacity(0.8)).cornerRadius(16) }
            TVTrackSynchronizationNotice(controls: session.controls.ks, switching: session.switching)
            if let error = session.error {
                VStack(spacing: 24) { Text(error); Button("返回", action: finish) }.padding(40).background(.black.opacity(0.9))
            }
        }.foregroundStyle(.white).environment(\.colorScheme, .dark)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("tv.player.presentation")
            .task { await session.prepare() }
            .onExitCommand(perform: finish)
            .onDisappear { session.stop() }
    }
    private func finish() {
        guard !closing else { return }
        closing = true
        session.controls.record("finish", immediate: true)
        session.stop()
        close()
        session.controls.record("closeRequested", immediate: true)
    }
}

private struct TVTrackSynchronizationNotice: View {
    @ObservedObject var controls: TVKSPlaybackControls
    let switching: Bool

    var body: some View {
        if switching || controls.isSynchronizingTracks {
            VStack {
                Text("正在切换音轨或字幕…").padding(18).background(.black.opacity(0.8))
                Spacer()
            }.padding(.top, 90).allowsHitTesting(false)
        }
    }
}
