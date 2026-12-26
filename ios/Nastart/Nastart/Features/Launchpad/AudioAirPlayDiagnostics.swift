import AVFoundation
import NetworkMedia

/// Reads the sender's active AVAudioSession. A remote receiver's PCM format is not exposed here.
final class AudioOutputDiagnostics: @unchecked Sendable {
    private static let generationLock = NSLock()
    private static var lastGeneration = 0

    static func nextGeneration() -> Int {
        generationLock.lock()
        defer { generationLock.unlock() }
        lastGeneration += 1
        return lastGeneration
    }

    struct Snapshot: Equatable {
        let sampledAt: UInt64
        let routeIdentity: [String]
        let details: [String: String]

        init(_ session: AVAudioSession, sampledAt: UInt64 = DispatchTime.now().uptimeNanoseconds) {
            self.sampledAt = sampledAt
            let route = session.currentRoute
            routeIdentity = Self.identity(route)
            details = [
                "outputPorts": AudioSessionRoutingPolicy.portTypes(from: route),
                "sampleRateHz": String(format: "%.2f", session.sampleRate),
                "ioBufferDurationMs": String(format: "%.3f", session.ioBufferDuration * 1_000),
                "outputChannels": "\(session.outputNumberOfChannels)",
                "outputLatencyMs": String(format: "%.3f", session.outputLatency * 1_000),
                "category": session.category.rawValue,
                "mode": session.mode.rawValue,
                "routeSharingPolicy": "\(session.routeSharingPolicy.rawValue)",
                "categoryOptions": "\(session.categoryOptions.rawValue)",
                "sampleUptimeMs": "\(sampledAt / 1_000_000)",
            ]
        }

        init(sampledAt: UInt64, routeIdentity: [String], details: [String: String]) {
            self.sampledAt = sampledAt
            self.routeIdentity = routeIdentity
            self.details = details
        }

        static func identity(_ route: AVAudioSessionRouteDescription) -> [String] {
            route.outputs.map { $0.portType.rawValue + "|" + $0.uid }.sorted()
        }
    }

    struct SessionInterface {
        var setCategory: () throws -> Void
        var setActive: () throws -> Void
        var currentSnapshot: () -> Snapshot
        var recordEvent: (DiagnosticLogLevel, String, [String: String]) -> Void
        var scheduleCheckpoint: (TimeInterval, @escaping @Sendable () -> Void) -> Void = { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        static let live = SessionInterface(
            setCategory: {
                // Playback already receives the system's AirPlay behavior without .allowAirPlay.
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
            },
            setActive: {
                try AVAudioSession.sharedInstance().setActive(true)
            },
            currentSnapshot: { Snapshot(AVAudioSession.sharedInstance()) },
            recordEvent: { level, key, details in
                DiagnosticLogStore.shared.record(level, categoryKey: "diagnostics.category.media",
                    messageKey: key, details: details)
            }
        )
    }

    let generation: Int
    private let engine: String
    private let source: String
    private let session: SessionInterface
    private let stateLock = NSLock()
    private var lastOutput: Snapshot?
    private var transition = 0
    private var isActive = false

    init(generation: Int, engine: String, isLocal: Bool, session: SessionInterface = .live) {
        self.generation = generation
        self.engine = engine
        self.source = isLocal ? "local" : "network"
        self.session = session
    }

    func configure(_ phase: String) {
        stateLock.lock()
        isActive = true
        stateLock.unlock()

        recordOperation("setCategory", phase: phase, apply: session.setCategory)
        recordOperation("setActive", phase: phase, apply: session.setActive)
        let snapshot = session.currentSnapshot()

        stateLock.lock()
        if lastOutput == nil { lastOutput = snapshot }
        let activeTransition = transition
        stateLock.unlock()

        recordSnapshot(snapshot, stage: phase)
        if phase == "start" {
            scheduleSteadyCheckpoints(routeIdentity: snapshot.routeIdentity,
                expectedTransition: activeTransition, reasonLabel: "start",
                checkpoints: [(1.0, "startAfter1s"), (30.0, "startAfter30s")])
        }
    }

    func observeWhilePlaying() {
        let now = DispatchTime.now().uptimeNanoseconds
        stateLock.lock()
        guard isActive else { stateLock.unlock(); return }
        if let lastOutput, now - lastOutput.sampledAt < 500_000_000 {
            stateLock.unlock()
            return
        }
        stateLock.unlock()

        let snapshot = session.currentSnapshot()
        // A clock callback can arrive before the route notification for the new output.
        stateLock.lock()
        if isActive, lastOutput == nil || lastOutput?.routeIdentity == snapshot.routeIdentity {
            lastOutput = snapshot
        }
        stateLock.unlock()
    }

    func routeChanged(previous: AVAudioSessionRouteDescription?, reason: UInt) {
        let previousIdentity = previous.map(Snapshot.identity)
        let previousPorts = AudioSessionRoutingPolicy.portTypes(from: previous)
        routeChanged(previousIdentity: previousIdentity, previousPorts: previousPorts, reason: reason)
    }

    func routeChanged(previousIdentity: [String]?, previousPorts: String, reason: UInt) {
        stateLock.lock()
        guard isActive else { stateLock.unlock(); return }
        let observedTransition = transition
        stateLock.unlock()

        let after = session.currentSnapshot()
        let reasonLabel = AudioSessionRoutingPolicy.reasonLabel(for: reason)
        let configurationChanged = reason == AVAudioSession.RouteChangeReason.categoryChange.rawValue
            || reason == AVAudioSession.RouteChangeReason.routeConfigurationChange.rawValue

        stateLock.lock()
        guard isActive, transition == observedTransition else { stateLock.unlock(); return }
        let priorOutput = lastOutput
        lastOutput = after
        // A configuration notification on the same endpoint does not restart the measurement window.
        if configurationChanged, priorOutput?.routeIdentity == after.routeIdentity {
            stateLock.unlock()
            recordSnapshot(after, stage: "routeOutputUnchanged", extra: [
                "transition": "\(observedTransition)", "reason": reasonLabel,
            ])
            return
        }
        transition += 1
        let ticket = transition
        stateLock.unlock()

        if let priorOutput {
            let ageMs = after.sampledAt >= priorOutput.sampledAt
                ? "\((after.sampledAt - priorOutput.sampledAt) / 1_000_000)" : "0"
            let basis: String
            if let previousIdentity, priorOutput.routeIdentity == previousIdentity {
                basis = "previousRouteMatched"
            } else {
                basis = previousIdentity == nil ? "lastObservedPreviousMissing" : "lastObservedRouteMismatch"
            }
            recordSnapshot(priorOutput, stage: "routeBefore", extra: [
                "transition": "\(ticket)", "reason": reasonLabel, "basis": basis,
                "previousPorts": previousPorts, "sampleAgeMs": ageMs,
            ])
        } else {
            recordSnapshot(nil, stage: "routeBefore", extra: [
                "transition": "\(ticket)", "reason": reasonLabel,
                "basis": previousIdentity == nil ? "previousRouteMissing" : "previousOutputUnobserved",
                "previousPorts": previousPorts,
            ])
        }

        recordSnapshot(after, stage: "routeImmediate", extra: ["transition": "\(ticket)", "reason": reasonLabel])
        scheduleSteadyCheckpoints(routeIdentity: after.routeIdentity,
            expectedTransition: ticket, reasonLabel: reasonLabel,
            checkpoints: [(1.0, "routeAfter1s"), (30.0, "routeAfter30s")])
    }

    func stop() {
        stateLock.lock()
        isActive = false
        transition += 1
        lastOutput = nil
        stateLock.unlock()
    }

    #if DEBUG
    func observeAVPlayerExternalPlayback(_ active: Bool) {
        stateLock.lock()
        let activeNow = isActive
        stateLock.unlock()
        guard activeNow else { return }
        recordSnapshot(session.currentSnapshot(), stage: "avExternalPlayback",
            extra: ["externalPlaybackActive": "\(active)"])
    }
    #endif

    private func scheduleSteadyCheckpoints(
        routeIdentity: [String],
        expectedTransition: Int,
        reasonLabel: String,
        checkpoints: [(TimeInterval, String)]
    ) {
        for (delay, checkpoint) in checkpoints {
            session.scheduleCheckpoint(delay) { [weak self] in
                guard let self else { return }
                self.stateLock.lock()
                let stillMatching = self.isActive && self.transition == expectedTransition
                self.stateLock.unlock()
                guard stillMatching else { return }

                let snapshot = self.session.currentSnapshot()
                guard snapshot.routeIdentity == routeIdentity else { return }

                self.stateLock.lock()
                guard self.isActive, self.transition == expectedTransition else {
                    self.stateLock.unlock()
                    return
                }
                self.lastOutput = snapshot
                self.stateLock.unlock()
                self.recordSnapshot(snapshot, stage: checkpoint,
                    extra: ["transition": "\(expectedTransition)", "reason": reasonLabel])
            }
        }
    }

    private func recordOperation(_ operation: String, phase: String, apply: () throws -> Void) {
        var details = baseDetails.merging(["operation": operation, "phase": phase,
            "uptimeMs": "\(DispatchTime.now().uptimeNanoseconds / 1_000_000)"]) { _, new in new }
        let level: DiagnosticLogLevel
        do {
            try apply()
            details["result"] = "ok"
            level = .info
        } catch {
            let error = error as NSError
            details["result"] = "failed"
            details["errorDomain"] = error.domain
            details["errorCode"] = "\(error.code)"
            level = .warning
        }
        session.recordEvent(level, "diagnostics.media.audio_session_operation", details)
    }

    private var baseDetails: [String: String] {
        ["generation": "\(generation)", "engine": engine, "source": source]
    }

    private func recordSnapshot(_ snapshot: Snapshot?, stage: String, extra: [String: String] = [:]) {
        let details = baseDetails
            .merging(snapshot?.details ?? [:]) { _, new in new }
            .merging(extra) { _, new in new }
            .merging(["stage": stage, "measurement": "senderAVAudioSession"]) { _, new in new }
        session.recordEvent(.info, "diagnostics.media.audio_output_snapshot", details)
    }
}

enum AudioVLCOutputEventParser {
    struct ParsedEvent: Equatable {
        let signal: String
        let isWarning: Bool
        let isHighFrequency: Bool
        let fields: [String: String]
    }

    static func parse(module: String?, objectType: String?, message: String) -> ParsedEvent? {
        guard module == "audiounit_ios" || module == "coreaudio_common" || objectType == "audio output" else {
            return nil
        }
        if message.hasPrefix("analog AudioUnit output successfully opened") {
            return ParsedEvent(signal: "audioUnitOpened", isWarning: false, isHighFrequency: false, fields: [:])
        }
        if message == "opening AudioUnit output failed"
            || message.contains("AudioOutputUnitStart failed")
            || message.contains("cannot find any AudioComponent")
            || message.contains("cannot open AudioComponent")
            || message.contains("failed to set stream format")
            || message.contains("AudioUnitInitialize failed")
            || message.contains("AudioOutputUnitStop failed")
            || message.hasPrefix("failed to set IO mode")
            || message == "failed to set preferred sample rate"
            || message.hasPrefix("AVAudioSession playback change failed") {
            var fields: [String: String] = [:]
            if let status = trailingInteger(in: message, after: "OSStatus: ") {
                fields["osStatus"] = status
            }
            return ParsedEvent(signal: "audioUnitError", isWarning: true, isHighFrequency: false, fields: fields)
        }
        if message == "removing module \"audiounit_ios\"" {
            return ParsedEvent(signal: "audioUnitModuleRemoved", isWarning: false, isHighFrequency: false, fields: [:])
        }
        if message.hasPrefix("Audio route changed:") {
            let reason = trailingInteger(in: message, after: "Audio route changed:")
            return ParsedEvent(signal: "vlcRouteCallback", isWarning: false, isHighFrequency: false,
                fields: reason.map { ["reasonRaw": $0] } ?? [:])
        }
        if message.hasPrefix("Current AU format: [") {
            var fields: [String: String] = [:]
            let parts = message.dropFirst("Current AU format: [".count).split(separator: "[").map {
                String($0.prefix { $0 != "]" })
            }
            if parts.count >= 2 {
                fields["auSampleRateHz"] = parts[0]
                fields["auFourCC"] = parts[1]
            }
            return ParsedEvent(signal: "auFormat", isWarning: false, isHighFrequency: false, fields: fields)
        }
        if message.hasPrefix("Output on ") {
            var fields: [String: String] = [:]
            let rest = message.dropFirst("Output on ".count)
            if let comma = rest.firstIndex(of: ",") {
                fields["vlcPortKind"] = String(rest[..<comma])
            }
            if let channels = trailingInteger(in: message, after: "channel count:") {
                fields["vlcChannelCount"] = channels
            }
            if let spatial = trailingInteger(in: message, after: "spatialAudioEnabled ") {
                fields["spatialAudioEnabled"] = spatial
            }
            return ParsedEvent(signal: "vlcOutputConfig", isWarning: false, isHighFrequency: false, fields: fields)
        }
        if message.hasPrefix("Current device has a new latency of ") || message.hasPrefix("Current device has a latency of ") {
            let prefix = message.hasPrefix("Current device has a new latency of ")
                ? "Current device has a new latency of "
                : "Current device has a latency of "
            let us = trailingInteger(in: message, after: prefix)
            return ParsedEvent(signal: "vlcLatency", isWarning: false, isHighFrequency: false,
                fields: us.map { ["latencyUs": $0] } ?? [:])
        }
        if message.hasPrefix("VLC can't handle this device latency, lowering it to ") {
            let us = trailingInteger(in: message, after: "lowering it to ")
            return ParsedEvent(signal: "vlcLatencyClamped", isWarning: true, isHighFrequency: false,
                fields: us.map { ["clampedLatencyUs": $0] } ?? [:])
        }
        if message.hasPrefix("underrun of "),
           let count = message.split(separator: " ").dropFirst(2).first.flatMap({ UInt64($0) }) {
            return ParsedEvent(signal: "underrunReported", isWarning: true, isHighFrequency: true,
                fields: ["reportedUnderrunBytes": "\(count)"])
        }
        if message.hasPrefix("playback way too late")
            || message.hasPrefix("playback too late")
            || message.hasPrefix("timing screwed")
            || message.hasPrefix("resampling stopped")
            || message == "cannot setup a resampler" {
            let kind = message.hasPrefix("playback") ? "lateBufferFlush" : "timingDrift"
            return ParsedEvent(signal: kind, isWarning: true, isHighFrequency: true, fields: [:])
        }
        return nil
    }

    private static func trailingInteger(in text: String, after marker: String) -> String? {
        guard let range = text.range(of: marker) else { return nil }
        let suffix = text[range.upperBound...].drop(while: { $0 == " " })
        var token = ""
        for ch in suffix {
            if (token.isEmpty && ch == "-") || ch.isNumber {
                token.append(ch)
            } else {
                break
            }
        }
        return token.isEmpty || token == "-" ? nil : token
    }
}

#if DEBUG && canImport(MobileVLCKit)
import MobileVLCKit
import OSLog

final class AudioVLCOutputTap {
    private static let tableLock = NSLock()
    private static let observations = NSMapTable<VLCLibrary, AudioVLCOutputObservation>.weakToStrongObjects()

    private let observation: AudioVLCOutputObservation
    private let generation: Int

    init(library: VLCLibrary, generation: Int) {
        self.generation = generation
        Self.tableLock.lock()
        let existing = Self.observations.object(forKey: library)
        let observation = existing ?? AudioVLCOutputObservation()
        if existing == nil {
            Self.observations.setObject(observation, forKey: library)
        }
        Self.tableLock.unlock()

        observation.setActiveGeneration(generation)
        // Attach once per VLCLibrary before playback starts; mutating library.loggers
        // during stop/teardown can ABBA-deadlock -[VLCLibrary setLoggers:] with _HandleMessage.
        if existing == nil {
            library.loggers = (library.loggers ?? []) + [observation]
        }
        self.observation = observation
    }

    func detach() {
        observation.clearActiveGeneration(generation)
    }

    deinit {
        observation.clearActiveGeneration(generation)
    }
}

/// Only publishes known audio output signals. VLC messages can contain source URLs.
private final class AudioVLCOutputObservation: NSObject, VLCLogging {
    var level: VLCLogLevel = .debug
    private static let log = Logger(subsystem: "com.changliwen.nastart", category: "VLCAudioOutput")
    private let lock = NSLock()
    private var activeGeneration: Int?
    private var lastHighFrequencyAt: UInt64?

    func setActiveGeneration(_ generation: Int) {
        lock.lock()
        activeGeneration = generation
        lastHighFrequencyAt = nil
        lock.unlock()
    }

    func clearActiveGeneration(_ generation: Int) {
        lock.lock()
        if activeGeneration == generation {
            activeGeneration = nil
        }
        lock.unlock()
    }

    func handleMessage(_ message: String, logLevel: VLCLogLevel, context: VLCLogContext?) {
        lock.lock()
        let generation = activeGeneration
        lock.unlock()
        guard let generation else { return }

        guard let parsed = AudioVLCOutputEventParser.parse(
            module: context?.module,
            objectType: context?.objectType,
            message: message
        ) else { return }

        let now = DispatchTime.now().uptimeNanoseconds
        if parsed.isHighFrequency {
            lock.lock()
            let shouldLog = activeGeneration == generation
                && (lastHighFrequencyAt.map { now >= $0 && now - $0 >= 250_000_000 } ?? true)
            if shouldLog { lastHighFrequencyAt = now }
            lock.unlock()
            guard shouldLog else { return }
        }
        var details = parsed.fields
        details["generation"] = "\(generation)"
        details["signal"] = parsed.signal
        details["uptimeMs"] = "\(now / 1_000_000)"
        DiagnosticLogStore.shared.record(
            parsed.isWarning ? .warning : .info,
            categoryKey: "diagnostics.category.media",
            messageKey: "diagnostics.media.audio_vlc_output",
            details: details
        )
        let summary = parsed.fields.keys.sorted().map { "\($0)=\(parsed.fields[$0] ?? "")" }.joined(separator: " ")
        let suffix = summary.isEmpty ? "" : " " + summary
        Self.log.notice("generation=\(generation, privacy: .public) event=\(parsed.signal, privacy: .public) uptimeMs=\(now / 1_000_000, privacy: .public)\(suffix, privacy: .public)")
    }
}
#endif

#if DEBUG && canImport(MobileVLCKit)
import Combine
import CryptoKit
import SwiftUI

@MainActor struct AudioAirPlayComparisonScene: View {
    @StateObject private var player = AudioAirPlayComparison()

    var body: some View {
        Form {
            Section("同源本地音频 · 1×") {
                Picker("试听素材", selection: Binding(
                    get: { player.selectedKind },
                    set: { player.selectKind($0) }
                )) {
                    ForEach(AudioAirPlayFixture.Kind.allCases) { kind in
                        Text(kind.pickerTitle).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(player.run != nil)
                .accessibilityIdentifier("audio.airplay.comparison.fixtureKind")

                if let fixture = player.fixture {
                    Text(fixture.formatSummary)
                    if let bandNote = fixture.kind.bandSummary {
                        Text(bandNote)
                            .font(.caption)
                            .foregroundStyle(DeviceInformationStyle.note)
                    }
                    Text("SHA-256 " + fixture.digest)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .accessibilityIdentifier("audio.airplay.comparison.fixture")
                } else if player.fixtureFailed {
                    Text("无法生成试听文件")
                } else {
                    ProgressView("正在生成试听文件")
                }
            }
            Section("播放") {
                Button("开始 VLC") { player.start(.vlc) }
                    .accessibilityIdentifier("audio.airplay.comparison.vlc")
                    .disabled(!player.canStart)
                Button("开始系统 AVPlayer") { player.start(.system) }
                    .accessibilityIdentifier("audio.airplay.comparison.avplayer")
                    .disabled(!player.canStart)
                if let run = player.run {
                    Text("\(run.engine.title) · 代次 \(run.generation)")
                        .accessibilityIdentifier("audio.airplay.comparison.run")
                    Text(AudioPlaybackSession.timeText(player.elapsed)).monospacedDigit()
                        .accessibilityIdentifier("audio.airplay.comparison.clock")
                    Button(player.isPaused ? "继续" : "暂停") { player.togglePause() }
                        .accessibilityIdentifier("audio.airplay.comparison.pause")
                }
                if !player.outputSummary.isEmpty {
                    Text(player.outputSummary)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(DeviceInformationStyle.note)
                        .accessibilityIdentifier("audio.airplay.comparison.output")
                }
                Button("停止本轮") { player.stop() }
                    .accessibilityIdentifier("audio.airplay.comparison.stop")
                    .disabled(player.run == nil)
            }
        }
        .nastartInlineStackedPageList()
        .navigationTitle("AirPlay 音频对照")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            PlaybackAirPlayRouteButton(accessibilityID: "audio.airplay.comparison.route")
                .frame(width: 44, height: 44)
        }
        .preferredColorScheme(.dark)
        .task { await player.prepare() }
        .onDisappear { player.close() }
    }
}

@MainActor private final class AudioAirPlayComparison: ObservableObject {
    enum Engine {
        case vlc, system
        var title: String { self == .vlc ? "VLC" : "AVPlayer" }
    }

    struct Run {
        let engine: Engine
        let generation: Int
    }

    @Published private(set) var selectedKind: AudioAirPlayFixture.Kind = .lowBandAAC
    @Published private(set) var fixture: AudioAirPlayFixture?
    @Published private(set) var fixtureFailed = false
    @Published private(set) var run: Run?
    @Published private(set) var isPaused = false
    @Published private(set) var elapsed = 0.0
    @Published private(set) var outputSummary = ""
    private var preparedFixtures: [AudioAirPlayFixture.Kind: AudioAirPlayFixture] = [:]
    private var prepareTask: Task<Void, Never>?
    private var vlc: AudioPlaybackSession?
    private var avPlayer: AVPlayer?
    private var avTimeObserver: Any?
    private var avDiagnostics: AudioOutputDiagnostics?
    private var observers = Set<AnyCancellable>()

    var canStart: Bool { fixture != nil && run == nil }

    func prepare() async {
        await loadFixture(selectedKind)
    }

    func selectKind(_ kind: AudioAirPlayFixture.Kind) {
        guard run == nil, kind != selectedKind else { return }
        selectedKind = kind
        fixtureFailed = false
        if let cached = preparedFixtures[kind] {
            fixture = cached
            return
        }
        fixture = nil
        prepareTask?.cancel()
        prepareTask = Task { [weak self] in
            await self?.loadFixture(kind)
        }
    }

    private func loadFixture(_ kind: AudioAirPlayFixture.Kind) async {
        if let cached = preparedFixtures[kind] {
            if selectedKind == kind {
                fixture = cached
                fixtureFailed = false
            }
            return
        }
        do {
            let ready = try await Task.detached(priority: .userInitiated) {
                try AudioAirPlayFixture.create(kind)
            }.value
            guard !Task.isCancelled else { ready.remove(); return }
            preparedFixtures[kind] = ready
            if selectedKind == kind {
                fixture = ready
                fixtureFailed = false
            }
        } catch {
            if !Task.isCancelled, selectedKind == kind {
                fixtureFailed = true
            }
        }
    }

    func start(_ engine: Engine) {
        guard canStart, let fixture else { return }
        switch engine {
        case .vlc:
            let session = AudioPlaybackSession(request: MediaPlaybackRequest(url: fixture.url,
                title: fixture.kind.requestTitle, contentKind: .audio, totalDurationSeconds: fixture.kind.durationSeconds))
            vlc = session
            run = Run(engine: engine, generation: session.playbackGeneration)
            session.onPlaybackEnded = { [weak self, weak session] in
                guard let self, self.vlc === session else { return }
                self.isPaused = true
            }
            session.$elapsedSeconds.sink { [weak self] in
                self?.elapsed = $0
                self?.refreshOutputSummary()
            }.store(in: &observers)
            session.$isPlaying.sink { [weak self, weak session] _ in
                if let session { self?.isPaused = session.isPausedIntent }
                self?.refreshOutputSummary()
            }.store(in: &observers)
            session.play()
            refreshOutputSummary()
        case .system:
            let player = AVPlayer(url: fixture.url)
            player.allowsExternalPlayback = true
            avPlayer = player
            let generation = AudioOutputDiagnostics.nextGeneration()
            let diagnostics = AudioOutputDiagnostics(generation: generation, engine: "AVPlayer", isLocal: true)
            avDiagnostics = diagnostics
            run = Run(engine: engine, generation: generation)
            observeAVPlayer(player, diagnostics: diagnostics)
            diagnostics.configure("start")
            player.playImmediately(atRate: 1)
            refreshOutputSummary()
        }
    }

    private func refreshOutputSummary() {
        let session = AVAudioSession.sharedInstance()
        let ports = AudioSessionRoutingPolicy.portTypes(from: session.currentRoute)
        let rateText = String(format: "%.0f Hz", session.sampleRate)
        let bufferText = String(format: "%.1f ms", session.ioBufferDuration * 1_000)
        outputSummary = "发送端：\(ports) · \(rateText) · \(session.outputNumberOfChannels) 声道 · 缓冲 \(bufferText)"
    }

    private func observeAVPlayer(_ player: AVPlayer, diagnostics: AudioOutputDiagnostics) {
        avTimeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self, weak player] time in
            MainActor.assumeIsolated {
                guard let self, let player, self.avPlayer === player else { return }
                self.elapsed = time.seconds
                if player.rate != 0 { diagnostics.observeWhilePlaying() }
                self.refreshOutputSummary()
            }
        }
        player.publisher(for: \.isExternalPlaybackActive, options: [.new])
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { diagnostics.observeAVPlayerExternalPlayback($0) }
            .store(in: &observers)
        NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak player] note in
                guard let self, let player, self.avPlayer === player else { return }
                let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
                let previous = note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
                if AudioSessionRoutingPolicy.routeChangeDecision(reasonRaw: reason,
                    wantsPlayback: !self.isPaused, isStopped: false) == .pauseOnDeviceDisconnect {
                    player.pause()
                    self.isPaused = true
                }
                diagnostics.routeChanged(previous: previous, reason: reason)
                self.refreshOutputSummary()
            }.store(in: &observers)
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak player] note in
                guard let self, let player, self.avPlayer === player,
                      note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue else { return }
                player.pause()
                self.isPaused = true
            }.store(in: &observers)
        NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification, object: player.currentItem)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak player] _ in
                guard let self, let player, self.avPlayer === player else { return }
                self.isPaused = true
            }.store(in: &observers)
    }

    func togglePause() {
        if let vlc {
            vlc.togglePlayback()
            isPaused = vlc.isPausedIntent
        } else if let avPlayer {
            if isPaused { avPlayer.playImmediately(atRate: 1) }
            else { avPlayer.pause() }
            isPaused.toggle()
        }
    }

    func stop() {
        observers.removeAll()
        vlc?.stop()
        vlc = nil
        avDiagnostics?.stop()
        avDiagnostics = nil
        if let avTimeObserver { avPlayer?.removeTimeObserver(avTimeObserver) }
        avTimeObserver = nil
        avPlayer?.pause()
        avPlayer?.replaceCurrentItem(with: nil)
        avPlayer = nil
        run = nil
        isPaused = false
        elapsed = 0
        outputSummary = ""
    }

    func close() {
        prepareTask?.cancel()
        prepareTask = nil
        stop()
        for cached in preparedFixtures.values {
            cached.remove()
        }
        preparedFixtures.removeAll()
        fixture = nil
    }
}

struct AudioAirPlayFixture: Sendable {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        case lowBandAAC
        case multibandFLAC

        var id: String { rawValue }

        var pickerTitle: String {
            switch self {
            case .lowBandAAC: return "AAC 低频"
            case .multibandFLAC: return "FLAC 多频段"
            }
        }

        var formatSummary: String {
            switch self {
            case .lowBandAAC: return "合成双声道 · 44.1 kHz · AAC · 120 秒"
            case .multibandFLAC: return "合成双声道 · 48 kHz · 16-bit FLAC · 36 秒"
            }
        }

        var bandSummary: String? {
            switch self {
            case .lowBandAAC: return "196/392 Hz（左）· 247/494 Hz（右），用于起声与连续性"
            case .multibandFLAC: return "0–12 秒 500/750 Hz · 12–24 秒 2/2.3 kHz · 24–36 秒 6/6.5 kHz"
            }
        }

        var requestTitle: String {
            switch self {
            case .lowBandAAC: return "AirPlay AAC 合成样本"
            case .multibandFLAC: return "AirPlay 多频段 FLAC 样本"
            }
        }

        var fileName: String {
            switch self {
            case .lowBandAAC: return "synthetic.m4a"
            case .multibandFLAC: return "synthetic-multiband.flac"
            }
        }

        var durationSeconds: Double {
            switch self {
            case .lowBandAAC: return 120.0
            case .multibandFLAC: return 36.0
            }
        }
    }

    let kind: Kind
    let url: URL
    let digest: String
    let actualFormat: String

    var formatSummary: String {
        switch kind {
        case .lowBandAAC:
            return kind.formatSummary
        case .multibandFLAC:
            return "合成双声道 · 48 kHz · 16-bit \(actualFormat) · 36 秒"
        }
    }

    static func create(_ kind: Kind = .lowBandAAC) throws -> Self {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("audio-airplay-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            let finalURL: URL
            let actualFormat: String
            switch kind {
            case .lowBandAAC:
                let url = directory.appendingPathComponent(kind.fileName)
                try writeAAC(to: url)
                finalURL = url
                actualFormat = "AAC"
            case .multibandFLAC:
                let flacURL = directory.appendingPathComponent(kind.fileName)
                do {
                    try writeMultibandLossless(to: flacURL, formatID: kAudioFormatFLAC)
                    finalURL = flacURL
                    actualFormat = "FLAC"
                } catch {
                    try? FileManager.default.removeItem(at: flacURL)
                    let wavURL = directory.appendingPathComponent("synthetic-multiband.wav")
                    try writeMultibandLossless(to: wavURL, formatID: kAudioFormatLinearPCM)
                    finalURL = wavURL
                    actualFormat = "WAV"
                }
            }
            let digest = SHA256.hash(data: try Data(contentsOf: finalURL)).map { String(format: "%02x", $0) }.joined()
            return Self(kind: kind, url: finalURL, digest: digest, actualFormat: actualFormat)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    private static func writeAAC(to url: URL) throws {
        let sampleRate = 44_100.0
        let frameCount = Int(sampleRate) * 120
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000,
        ])
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4_096),
              let channels = buffer.floatChannelData else { throw CocoaError(.fileWriteUnknown) }
        for offset in stride(from: 0, to: frameCount, by: Int(buffer.frameCapacity)) {
            let count = min(Int(buffer.frameCapacity), frameCount - offset)
            buffer.frameLength = AVAudioFrameCount(count)
            for index in 0..<count {
                let t = Double(offset + index) / sampleRate
                let fade = max(0, min(1, t * 3, (120 - t) * 3))
                let envelope = fade * (0.72 + 0.24 * sin(2 * .pi * 0.75 * t))
                channels[0][index] = Float(envelope * (0.095 * sin(2 * .pi * 196 * t) + 0.028 * sin(2 * .pi * 392 * t)))
                channels[1][index] = Float(envelope * (0.095 * sin(2 * .pi * 247 * t) + 0.028 * sin(2 * .pi * 494 * t)))
            }
            try file.write(from: buffer)
        }
    }

    private static func writeMultibandLossless(to url: URL, formatID: AudioFormatID) throws {
        let sampleRate = 48_000.0
        let segmentSeconds = 12.0
        let totalSeconds = segmentSeconds * 3.0
        let frameCount = Int(sampleRate * totalSeconds)
        let bands: [(left: Double, right: Double)] = [
            (500.0, 750.0),
            (2_000.0, 2_300.0),
            (6_000.0, 6_500.0),
        ]
        var settings: [String: Any] = [
            AVFormatIDKey: formatID,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
        ]
        if formatID == kAudioFormatLinearPCM {
            settings[AVLinearPCMIsFloatKey] = false
            settings[AVLinearPCMIsBigEndianKey] = false
        }
        let file = try AVAudioFile(forWriting: url, settings: settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4_096),
              let channels = buffer.floatChannelData else { throw CocoaError(.fileWriteUnknown) }
        for offset in stride(from: 0, to: frameCount, by: Int(buffer.frameCapacity)) {
            let count = min(Int(buffer.frameCapacity), frameCount - offset)
            buffer.frameLength = AVAudioFrameCount(count)
            for index in 0..<count {
                let t = Double(offset + index) / sampleRate
                let segmentIndex = min(bands.count - 1, max(0, Int(t / segmentSeconds)))
                let localT = t - Double(segmentIndex) * segmentSeconds
                let fade = max(0, min(1, localT / 0.05, (segmentSeconds - localT) / 0.05))
                let envelope = fade * 0.18
                let pair = bands[segmentIndex]
                channels[0][index] = Float(envelope * sin(2 * .pi * pair.left * localT))
                channels[1][index] = Float(envelope * sin(2 * .pi * pair.right * localT))
            }
            try file.write(from: buffer)
        }
    }

    func remove() {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}
#endif
