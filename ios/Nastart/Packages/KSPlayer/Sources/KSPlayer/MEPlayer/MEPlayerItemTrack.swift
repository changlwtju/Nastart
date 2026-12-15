//
//  Decoder.swift
//  KSPlayer
//
//  Created by kintan on 2018/3/9.
//
import AVFoundation
import CoreMedia
import Libavformat

protocol PlayerItemTrackProtocol: CapacityProtocol, AnyObject {
    init(mediaType: AVFoundation.AVMediaType, frameCapacity: UInt8, options: KSOptions)
    // 是否无缝循环
    var isLoopModel: Bool { get set }
    var isEndOfFile: Bool { get set }
    var delegate: CodecCapacityDelegate? { get set }
    var timestampOrigin: CMTime { get set }
    func decode()
    func prepareInitialSeek(time: TimeInterval)
    func seek(time: TimeInterval)
    func putPacket(packet: Packet)
//    func getOutputRender<Frame: ObjectQueueItem>(where predicate: ((Frame) -> Bool)?) -> Frame?
    func shutdown()
}

class SyncPlayerItemTrack<Frame: MEFrame>: PlayerItemTrackProtocol, CustomStringConvertible {
#if DEBUG
    fileprivate let seekFrameDiagnostics = KSSeekFrameDiagnostics()
#endif
    var seekTime = 0.0
    var timestampOrigin = CMTime.zero
    fileprivate let options: KSOptions
    fileprivate var decoderMap = [Int32: DecodeProtocol]()
    fileprivate var state = MECodecState.idle {
        didSet {
            if state == .finished {
                seekTime = 0
            }
        }
    }

    var isEndOfFile: Bool = false
    var packetCount: Int { 0 }
    let description: String
    weak var delegate: CodecCapacityDelegate?
    let mediaType: AVFoundation.AVMediaType
    let outputRenderQueue: CircularBuffer<Frame>
    var isLoopModel = false
    var frameCount: Int { outputRenderQueue.count }
    var frameMaxCount: Int {
        outputRenderQueue.maxCount
    }

    var fps: Float {
        outputRenderQueue.fps
    }

    required init(mediaType: AVFoundation.AVMediaType, frameCapacity: UInt8, options: KSOptions) {
        self.options = options
        self.mediaType = mediaType
        description = mediaType.rawValue
        // 默认缓存队列大小跟帧率挂钩,经测试除以4，最优
        if mediaType == .audio {
            outputRenderQueue = CircularBuffer(initialCapacity: Int(frameCapacity), expanding: false)
        } else if mediaType == .video {
            outputRenderQueue = CircularBuffer(initialCapacity: Int(frameCapacity), sorted: true, expanding: false)
        } else {
            // 有的图片字幕不按顺序来输出，所以要排序下。
            outputRenderQueue = CircularBuffer(initialCapacity: Int(frameCapacity), sorted: true)
        }
    }

    func decode() {
        isEndOfFile = false
        state = .decoding
    }

    // Before decode() there is no decode operation or queued data to flush.
    // Only establish the frame discard boundary for the initial demux seek.
    func prepareInitialSeek(time: TimeInterval) {
        seekTime = options.isAccurateSeek ? time : 0
    }

    func seek(time: TimeInterval) {
#if DEBUG
        if mediaType == .video { seekFrameDiagnostics.willSeek(target: time, now: CACurrentMediaTime()) }
#endif
        if options.isAccurateSeek {
            seekTime = time
        } else {
            seekTime = 0
        }
        isEndOfFile = false
        state = .flush
        outputRenderQueue.flush()
        isLoopModel = false
    }

    func putPacket(packet: Packet) {
        if state == .flush {
            flushCodecs()
            state = .decoding
        }
        if state == .decoding {
            doDecode(packet: packet)
        }
    }

    fileprivate func flushCodecs() {
#if DEBUG
        let revision = mediaType == .video ? seekFrameDiagnostics.prepareFlush() : nil
#endif
        decoderMap.values.forEach { $0.doFlushCodec() }
#if DEBUG
        if mediaType == .video { seekFrameDiagnostics.didFlush(revision: revision, now: CACurrentMediaTime()) }
#endif
    }

#if DEBUG
    private func observeSeekFrame(_ frame: MEFrame, discarded: Bool, token: Int?) {
        guard mediaType == .video else { return }
        let sum = frame.timestamp.addingReportingOverflow(frame.duration)
        let start = (frame.cmtime - timestampOrigin).seconds
        let end = sum.overflow ? nil : (frame.timebase.cmtime(for: sum.partialValue) - timestampOrigin).seconds
        seekFrameDiagnostics.frame(token: token, discarded: discarded, start: start, end: end,
            timebaseNum: frame.timebase.num, timebaseDen: frame.timebase.den,
            origin: timestampOrigin.seconds, now: CACurrentMediaTime())
    }
#endif

    func getOutputRender(where predicate: ((Frame, Int) -> Bool)?) -> Frame? {
        let outputFecthRender = outputRenderQueue.pop(where: predicate)
        if outputFecthRender == nil {
            if state == .finished, frameCount == 0 {
                delegate?.codecDidFinished(track: self)
            }
        }
        return outputFecthRender
    }

    func shutdown() {
        if state == .idle {
            return
        }
        state = .closed
        outputRenderQueue.shutdown()
    }

    private var lastPacketBytes = Int32(0)
    #if DEBUG
    private var diagnosticFrameSeekID: String?
    #endif
    private var lastPacketSeconds = Double(-1)
    var bitrate = Double(0)
    fileprivate func doDecode(packet: Packet) {
        if packet.isKeyFrame, packet.assetTrack.mediaType != .subtitle {
            let seconds = packet.seconds
            let diff = seconds - lastPacketSeconds
            if lastPacketSeconds < 0 || diff < 0 {
                bitrate = 0
                lastPacketBytes = 0
                lastPacketSeconds = seconds
            } else if diff > 1 {
                bitrate = Double(lastPacketBytes) / diff
                lastPacketBytes = 0
                lastPacketSeconds = seconds
            }
        }
        lastPacketBytes += packet.size
        let decoder = decoderMap.value(for: packet.assetTrack.trackID, default: makeDecode(assetTrack: packet.assetTrack))
//        var startTime = CACurrentMediaTime()
        let startupGeneration = options.videoStartupTiming.snapshot.generation
        let decodeStart = CACurrentMediaTime()
#if DEBUG
        let seekFrameToken = mediaType == .video ? seekFrameDiagnostics.token(now: decodeStart) : nil
        if mediaType == .video, packet.audioSwitchSeekID != nil,
           let delay = options.audioSwitchVideoDecodeDelayForTesting?(packet.assetTrack.trackID, packet.seconds - timestampOrigin.seconds),
           delay > 0 {
            Thread.sleep(forTimeInterval: delay)
        }
#endif
        if mediaType == .video {
            options.videoStartupTiming.record(.decodeInvocation, time: decodeStart, pts: packet.seconds,
                path: "beforeDecodeFrameCall", generation: startupGeneration)
        }
        decoder.decodeFrame(from: packet) { [weak self] result in
            guard let self else {
                return
            }
            do {
//                if packet.assetTrack.mediaType == .video {
//                    print("[video] decode time: \(CACurrentMediaTime()-startTime)")
//                    startTime = CACurrentMediaTime()
//                }
                let frame = try result.get()
                if self.state == .flush || self.state == .closed {
                    return
                }
                if self.mediaType == .video {
                    self.options.videoStartupTiming.record(.decodedCallback, time: CACurrentMediaTime(),
                        pts: frame.cmtime.seconds, path: "successfulDecodeCallbackBeforeSeekFilter", generation: startupGeneration)
                }
                if self.seekTime > 0 {
                    if frame.endsBeforeSeekTarget(self.seekTime, timestampOrigin: self.timestampOrigin) {
#if DEBUG
                        self.observeSeekFrame(frame, discarded: true, token: seekFrameToken)
#endif
                        if self.mediaType == .video {
                            self.options.videoStartupTiming.discardedBeforeTarget(generation: startupGeneration)
                        }
                        return
                    } else {
                        self.seekTime = 0.0
                    }
                }
                if let frame = frame as? Frame {
                    if self.mediaType == .video {
                        self.options.videoStartupTiming.record(.acceptedFrame, time: CACurrentMediaTime(),
                            pts: frame.cmtime.seconds, path: "postSeekTypedDecodeCallback", generation: startupGeneration)
                    }
                    if let audio = frame as? AudioFrame {
                        audio.decodedTrackID = packet.assetTrack.trackID
                        audio.audioSwitchSeekID = packet.audioSwitchSeekID
                    } else if let video = frame as? VideoVTBFrame {
                        video.audioSwitchSeekID = packet.audioSwitchSeekID
                    }
#if DEBUG
                    self.observeSeekFrame(frame, discarded: false, token: seekFrameToken)
                    if self.mediaType != .subtitle, let id = packet.seekDiagnosticID, id != self.diagnosticFrameSeekID {
                        self.diagnosticFrameSeekID = id
                        self.options.seekDiagnostic?("firstFrameReady", ["id": id, "media": self.mediaType.rawValue,
                            "generation": packet.seekDiagnosticGeneration.map(String.init) ?? "-",
                            "track": String(packet.assetTrack.trackID), "time": String((frame.cmtime - self.timestampOrigin).seconds),
                            "frameDuration": String(frame.timebase.cmtime(for: frame.duration).seconds),
                            "presentable": String((frame as? VideoVTBFrame)?.corePixelBuffer != nil)])
                    }
#endif
                    self.outputRenderQueue.push(frame)
#if DEBUG
                    if self.mediaType == .video {
                        self.seekFrameDiagnostics.didReturnFromPush(token: seekFrameToken, now: CACurrentMediaTime())
                    }
#endif
                    self.outputRenderQueue.fps = packet.assetTrack.nominalFrameRate
                    if frame is SubtitleFrame {
                        #if DEBUG
                        if let subtitle = frame as? SubtitleFrame {
                            self.options.embeddedSubtitleDisplaySetDecoded?(packet.assetTrack.trackID,
                                subtitle.part.start, subtitle.part.image != nil, CACurrentMediaTime())
                            if let id = packet.seekDiagnosticID {
                                self.options.seekDiagnostic?("subtitleEnqueued", ["id": id,
                                    "track": String(packet.assetTrack.trackID), "packetPTS": String(packet.seconds),
                                    "start": String(subtitle.part.start), "end": String(subtitle.part.end),
                                    "displaySet": subtitle.part.image == nil ? "clear" : "bitmap"])
                            }
                        }
                        #endif
                        self.options.embeddedSubtitleFrameDecoded?(packet.assetTrack.trackID)
                    }
                }
            } catch {
                KSLog("Decoder did Failed : \(error)")
                if decoder is VideoToolboxDecode {
                    decoder.shutdown()
                    self.decoderMap[packet.assetTrack.trackID] = FFmpegDecode(assetTrack: packet.assetTrack, options: self.options)
                    self.options.videoDecoderSelected?("ffmpegAfterVideoToolboxFailure")
                    KSLog("VideoCodec switch to software decompression")
                    self.doDecode(packet: packet)
                } else {
                    self.state = .failed
                }
            }
        }
        if mediaType == .video {
            options.videoStartupTiming.recordWork(.videoDecodeCall, start: decodeStart,
                end: CACurrentMediaTime(), generation: startupGeneration)
        }
        if options.decodeAudioTime == 0, mediaType == .audio {
            options.decodeAudioTime = CACurrentMediaTime()
        }
        if options.decodeVideoTime == 0, mediaType == .video {
            options.decodeVideoTime = CACurrentMediaTime()
        }
    }
}

final class AsyncPlayerItemTrack<Frame: MEFrame>: SyncPlayerItemTrack<Frame> {
    private let operationQueue = OperationQueue()
    private var decodeOperation: BlockOperation!
    // 无缝播放使用的PacketQueue
    private var loopPacketQueue: CircularBuffer<Packet>?
    var packetQueue = CircularBuffer<Packet>()
    override var packetCount: Int { packetQueue.count }
    override var isLoopModel: Bool {
        didSet {
            if isLoopModel {
                loopPacketQueue = CircularBuffer<Packet>()
                isEndOfFile = true
            } else {
                if let loopPacketQueue {
                    packetQueue.shutdown()
                    packetQueue = loopPacketQueue
                    self.loopPacketQueue = nil
                    if decodeOperation.isFinished {
                        decode()
                    }
                }
            }
        }
    }

    required init(mediaType: AVFoundation.AVMediaType, frameCapacity: UInt8, options: KSOptions) {
        super.init(mediaType: mediaType, frameCapacity: frameCapacity, options: options)
        operationQueue.name = "KSPlayer_" + mediaType.rawValue
        operationQueue.maxConcurrentOperationCount = 1
        operationQueue.qualityOfService = .userInteractive
    }

    override func putPacket(packet: Packet) {
        if isLoopModel {
            loopPacketQueue?.push(packet)
        } else {
            packetQueue.push(packet)
        }
    }

    override func decode() {
        isEndOfFile = false
        guard operationQueue.operationCount == 0 else { return }
        decodeOperation = BlockOperation { [weak self] in
            guard let self else { return }
            Thread.current.name = self.operationQueue.name
            Thread.current.stackSize = KSOptions.stackSize
            self.decodeThread()
        }
        decodeOperation.queuePriority = .veryHigh
        decodeOperation.qualityOfService = .userInteractive
        operationQueue.addOperation(decodeOperation)
    }

    private func decodeThread() {
        state = .decoding
        isEndOfFile = false
        decoderMap.values.forEach { $0.decode() }
        outerLoop: while !decodeOperation.isCancelled {
            switch state {
            case .idle:
                break outerLoop
            case .finished, .closed, .failed:
                decoderMap.values.forEach { $0.shutdown() }
                decoderMap.removeAll()
                break outerLoop
            case .flush:
                flushCodecs()
                state = .decoding
            case .decoding:
                if isEndOfFile, packetQueue.count == 0 {
                    state = .finished
                } else {
                    guard let packet = packetQueue.pop(wait: true), state != .flush, state != .closed else {
                        continue
                    }
                    autoreleasepool {
                        doDecode(packet: packet)
                    }
                }
            }
        }
    }

    override func seek(time: TimeInterval) {
        if decodeOperation.isFinished {
            decode()
        }
        packetQueue.flush()
        super.seek(time: time)
        loopPacketQueue = nil
    }

    override func shutdown() {
        if state == .idle {
            return
        }
        super.shutdown()
        packetQueue.shutdown()
    }
}

public extension Dictionary {
    mutating func value(for key: Key, default defaultValue: @autoclosure () -> Value) -> Value {
        if let value = self[key] {
            return value
        } else {
            let value = defaultValue()
            self[key] = value
            return value
        }
    }
}

protocol DecodeProtocol {
    func decode()
    func decodeFrame(from packet: Packet, completionHandler: @escaping (Result<MEFrame, Error>) -> Void)
    func doFlushCodec()
    func shutdown()
}

extension SyncPlayerItemTrack {
    func makeDecode(assetTrack: FFmpegAssetTrack) -> DecodeProtocol {
        autoreleasepool {
            if mediaType == .subtitle {
                return SubtitleDecode(assetTrack: assetTrack, options: options)
            } else {
                if mediaType == .video, options.asynchronousDecompression, options.hardwareDecode,
                   let session = DecompressionSession(assetTrack: assetTrack, options: options)
                {
                    options.videoDecoderSelected?("videoToolboxAsync")
                    return VideoToolboxDecode(options: options, session: session)
                } else {
                    if mediaType == .video {
                        options.videoDecoderSelected?(options.hardwareDecode
                            ? "ffmpegVideoToolboxEligible" : "ffmpegSoftware")
                    }
                    return FFmpegDecode(assetTrack: assetTrack, options: options)
                }
            }
        }
    }
}

#if DEBUG
extension SyncPlayerItemTrack: KSSeekFrameCapacity {
    func seekFrameDiagnosticSnapshot(now: TimeInterval) -> [String: String] {
        guard mediaType == .video, let before = seekFrameDiagnostics.snapshot(now: now) else { return [:] }
        // The probe and queue have separate locks. A seek between these reads
        // invalidates this snapshot; otherwise the combined read is still sequential.
        let origin = timestampOrigin
        let queue = outputRenderQueue.diagnosticSnapshot(limit: 64) { frame -> (start: Double, end: Double)? in
            let sum = frame.timestamp.addingReportingOverflow(frame.duration)
            guard !sum.overflow, frame.duration > 0, frame.timebase.num > 0, frame.timebase.den > 0 else { return nil }
            let start = (frame.cmtime - origin).seconds
            let end = (frame.timebase.cmtime(for: sum.partialValue) - origin).seconds
            return start.isFinite && end.isFinite && end > start ? (start, end) : nil
        }
        guard seekFrameDiagnostics.token(now: now) == before.token else { return [:] }
        var fields = before.fields
        fields["videoSeekQueueSnapshotAvailable"] = String(queue != nil)
        if let queue {
            let intervals = queue.values.compactMap { $0 }
            fields["videoSeekQueueFrames"] = String(queue.count)
            fields["videoSeekQueueValidIntervals"] = String(intervals.count)
            fields["videoSeekQueueInvalidIntervals"] = String(queue.count - intervals.count)
            if intervals.count == queue.count, let coverage = KSSeekFrameDiagnostics.coverage(intervals) {
                fields["videoSeekQueueSpanSeconds"] = String(coverage.span)
                fields["videoSeekQueueUnionSeconds"] = String(coverage.union)
                fields["videoSeekQueueGapSeconds"] = String(coverage.gaps)
                fields["videoSeekQueueFirstStartSeconds"] = String(intervals.map(\.start).min()!)
                fields["videoSeekQueueLastEndSeconds"] = String(intervals.map(\.end).max()!)
            }
        }
        return fields
    }
}
#endif
