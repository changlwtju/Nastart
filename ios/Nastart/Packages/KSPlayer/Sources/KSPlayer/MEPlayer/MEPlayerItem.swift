//
//  MEPlayerItem.swift
//  KSPlayer
//
//  Created by kintan on 2018/3/9.
//

import AVFoundation
import FFmpegKit
import Libavcodec
import Libavfilter
import Libavformat

public final class MEPlayerItem: Sendable {
    private let url: URL
    private let options: KSOptions
    private let operationQueue = OperationQueue()
    private let seekQueue = DispatchQueue(label: "KSPlayer.seek", qos: .userInteractive)
    private let condition = NSCondition()
    private var formatCtx: UnsafeMutablePointer<AVFormatContext>?
    private var outputFormatCtx: UnsafeMutablePointer<AVFormatContext>?
    private var outputPacket: UnsafeMutablePointer<AVPacket>?
    private var streamMapping = [Int: Int]()
    private var openOperation: BlockOperation?
    private var readOperation: BlockOperation?
    private var closeOperation: BlockOperation?
    // Immutable across the seek and demux queues. The legacy MediaPlayback
    // completion is always called on the main queue.
    private struct SeekRequest: @unchecked Sendable {
        let id: UUID
        let time: TimeInterval
        let pausedTimestampPreview: Bool
        let subtitlePrerollReady: (@MainActor @Sendable () -> Void)?
        let playingAudioTrackID: Int32?
        let completion: (Bool) -> Void
        var diagnosticGeneration: Int?
    }
    private let seekLock = NSLock()
    private var pendingSeek: SeekRequest?
    private var seekGeneration: UInt64 = 0
    private struct AudioSwitchRecovery {
        let id: UUID
        let track: Int32
        let target: TimeInterval
        var waiting = true
    }
    private var audioSwitchRecovery: AudioSwitchRecovery?
    private var audioClockRunning = false
    private var audioClockEpoch = 0
    // Owned by the demux read operation, including cancellation on the next seek.
    private var activeSubtitlePreroll: (time: TimeInterval, ready: @MainActor @Sendable () -> Void)?
    #if DEBUG
    // The read thread owns the packet window. The seek lock protects output observations.
    private struct SeekReadWindow {
        let id: String
        let target: TimeInterval
        var packets = 0
        var firstByte: Int64?
        var lastByte: Int64?
        var firstVideoSeen = false
        var lastTime: TimeInterval?
    }
    private var seekReadWindow: SeekReadWindow?
    private var currentReadSeekID: String?
    private var currentReadSeekGeneration: Int?
    private var awaitingAudioSwitchVideoKey = false
    private struct SeekOutputDiagnostic {
        let id: String
        let generation: String
        let target: TimeInterval
        let audioTrack: Int32?
        var loggedAudioPacket = false
        var loggedPlayable = false
        var bufferBlocker: String?
        var loggedPull = false
        var loggedPCM = false
    }
    private var seekOutputDiagnostic: SeekOutputDiagnostic?
    #endif
    // 没有音频数据可以渲染
    private var isAudioStalled = true
    private var audioClock = KSClock()
    private var videoClock = KSClock()
    private var isFirst = true
    private var isSeek = false
    private var allPlayerItemTracks = [PlayerItemTrackProtocol]()
    private var maxFrameDuration = 10.0
    private var videoAudioTracks = [CapacityProtocol]()
    private var videoTrack: SyncPlayerItemTrack<VideoVTBFrame>?
    private var audioTrack: SyncPlayerItemTrack<AudioFrame>?
    private(set) var assetTracks = [FFmpegAssetTrack]()
    private var videoAdaptation: VideoAdaptationState?
    private var videoDisplayCount = UInt8(0)
    private var hasDisplayedVideoFrame = false
    private var readPacketLogCount = 0
    private var seekByBytes = false
    private var didReportFirstAudioPCM = false
    private var lastVideoDisplayTime = CACurrentMediaTime()
    public private(set) var chapters: [Chapter] = []
    public var currentPlaybackTime: TimeInterval {
        if state == .seeking, let target = seekLock.withLock({ pendingSeek?.time }) { return target }
        return (mainClock().time - startTime).seconds
    }

    private var startTime = CMTime.zero
    public private(set) var duration: TimeInterval = 0
    public private(set) var fileSize: Double = 0
    public private(set) var naturalSize = CGSize.zero
    private var error: NSError? {
        didSet {
            if error != nil {
                state = .failed
            }
        }
    }

    private var state = MESourceState.idle {
        didSet {
            switch state {
            case .opened:
                delegate?.sourceDidOpened()
            case .reading:
                timer.fireDate = Date.distantPast
            case .closed:
                timer.invalidate()
            case .failed:
                delegate?.sourceDidFailed(error: error)
                timer.fireDate = Date.distantFuture
            case .idle, .opening, .seeking, .paused, .finished:
                break
            }
        }
    }

    private static func normalizedDuration(_ rawDuration: Int64) -> TimeInterval {
        let maximumPlausibleMediaDuration: TimeInterval = 24 * 60 * 60
        guard rawDuration > 0 else { return 0 }
        let seconds = TimeInterval(rawDuration) / TimeInterval(AV_TIME_BASE)
        guard seconds.isFinite, seconds <= maximumPlausibleMediaDuration else {
            KSLog(level: .warning, "Ignoring implausible FFmpeg duration \(rawDuration)")
            return 0
        }
        return seconds
    }

    static func normalizedStartTime(_ rawStartTime: Int64) -> CMTime {
        // FFmpeg's start_time is a timestamp origin, not an elapsed duration.
        // Broadcast TS recordings may start beyond 24 hours, and other
        // containers may start below zero. Preserve every known origin so
        // clocks and seeks use the same timeline as the decoded frames.
        guard rawStartTime != Int64.min else { return .zero } // AV_NOPTS_VALUE
        return CMTime(value: rawStartTime, timescale: AV_TIME_BASE)
    }

    static func initialSeekParameters(startTime: CMTime, position: TimeInterval,
                                      accurate: Bool) -> (timestamp: Int64, maximum: Int64, flags: Int32) {
        let timestamp = CMTimeConvertScale(startTime + CMTime(seconds: position),
                                          timescale: AV_TIME_BASE, method: .default).value
        // This value is in AV_TIME_BASE units. AVSEEK_FLAG_BYTE would instead
        // interpret it as a byte offset, potentially seeking beyond a TS file.
        return (timestamp, accurate ? timestamp : Int64.max, 0)
    }

    static func usesByteSeeking(formatFlags: Int32, formatName: String,
                                accurate: Bool, prefersTimestampSeeking: Bool) -> Bool {
        // Average bitrate and a previously rendered packet's byte position
        // cannot locate an exact media time. In particular, a paused preview
        // may leave the audio byte position on the pre-seek timeline.
        !accurate && !prefersTimestampSeeking && (formatFlags & AVFMT_NO_BYTE_SEEK == 0)
            && (formatFlags & AVFMT_TS_DISCONT != 0) && formatName != "ogg"
    }

    private lazy var timer: Timer = .scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
        self?.codecDidChangeCapacity()
    }

    lazy var dynamicInfo = DynamicInfo { [weak self] in
        // metadata可能会实时变化。所以把它放在DynamicInfo里面
        toDictionary(self?.formatCtx?.pointee.metadata)
    } bytesRead: { [weak self] in
        self?.formatCtx?.pointee.pb?.pointee.bytes_read ?? 0
    } audioBitrate: { [weak self] in
        Int(8 * (self?.audioTrack?.bitrate ?? 0))
    } videoBitrate: { [weak self] in
        Int(8 * (self?.videoTrack?.bitrate ?? 0))
    }

    private static var onceInitial: Void = {
        var result = avformat_network_init()
        av_log_set_callback { ptr, level, format, args in
            guard let format else {
                return
            }
            var log = String(cString: format)
            let arguments: CVaListPointer? = args
            if let arguments {
                log = NSString(format: log, arguments: arguments) as String
            }
            if let ptr {
                let avclass = ptr.assumingMemoryBound(to: UnsafePointer<AVClass>.self).pointee
                if avclass == avfilter_get_class() {
                    let context = ptr.assumingMemoryBound(to: AVFilterContext.self).pointee
                    if let opaque = context.graph?.pointee.opaque {
                        let options = Unmanaged<KSOptions>.fromOpaque(opaque).takeUnretainedValue()
                        options.filter(log: log)
                    }
                }
            }
            // 找不到解码器
            if log.hasPrefix("parser not found for codec") {
                KSLog(level: .error, "FFmpeg parser unavailable")
            }
            // FFmpeg formats URLs, headers and paths into its arguments.
            // The filter still receives the original message in-process.
            KSLog(level: LogLevel(rawValue: level) ?? .warning, String(cString: format))
        }
    }()

    weak var delegate: MEPlayerDelegate?
    public init(url: URL, options: KSOptions) {
        self.url = url
        self.options = options
        timer.fireDate = Date.distantFuture
        operationQueue.name = "KSPlayer_" + String(describing: self).components(separatedBy: ".").last!
        operationQueue.maxConcurrentOperationCount = 1
        operationQueue.qualityOfService = .userInteractive
        _ = MEPlayerItem.onceInitial
    }

    func select(track: some MediaPlayerTrack, performSeek: Bool = true) -> Bool {
        if track.isEnabled {
            return false
        }
        assetTracks.filter { $0.mediaType == track.mediaType }.forEach {
            $0.isEnabled = track === $0
        }
        guard let assetTrack = track as? FFmpegAssetTrack else {
            return false
        }
        if assetTrack.mediaType == .video {
            findBestAudio(videoTrack: assetTrack)
        } else if assetTrack.mediaType == .subtitle {
            if assetTrack.isImageSubtitle {
                if !options.isSeekImageSubtitle {
                    return false
                }
            } else {
                return false
            }
        }
        if performSeek {
            seek(time: currentPlaybackTime) { _ in }
        }
        return true
    }
}

// MARK: private functions

extension MEPlayerItem {
    private func openThread() {
        avformat_close_input(&self.formatCtx)
        formatCtx = avformat_alloc_context()
        guard let formatCtx else {
            error = NSError(errorCode: .formatCreate)
            return
        }
        var interruptCB = AVIOInterruptCB()
        interruptCB.opaque = Unmanaged.passUnretained(self).toOpaque()
        interruptCB.callback = { ctx -> Int32 in
            guard let ctx else {
                return 0
            }
            let formatContext = Unmanaged<MEPlayerItem>.fromOpaque(ctx).takeUnretainedValue()
            switch formatContext.state {
            case .finished, .closed, .failed:
                return 1
            default:
                return 0
            }
        }
        formatCtx.pointee.interrupt_callback = interruptCB
        // avformat_close_input这个函数会调用io_close2。但是自定义协议是不会调用io_close2这个函数
//        formatCtx.pointee.io_close2 = { _, _ -> Int32 in
//            0
//        }
        setHttpProxy()
        if let probesize = options.probesize {
            options.formatContextOptions["probesize"] = probesize
        }
        if let maxAnalyzeDuration = options.maxAnalyzeDuration {
            options.formatContextOptions["analyzeduration"] = maxAnalyzeDuration
        }
        var avOptions = options.formatContextOptions.avOptions
        if let pb = options.process(url: url) {
            // 如果要自定义协议的话，那就用avio_alloc_context，对formatCtx.pointee.pb赋值
            formatCtx.pointee.pb = pb.getContext()
        }
        let urlString: String
        if url.isFileURL {
            urlString = url.path
        } else {
            urlString = url.absoluteString
        }
        let inputFormat = options.forcedInputFormatName.flatMap { av_find_input_format($0) }
        NSLog(
            "KSPlayer: avformat_open_input started localFile=\(url.isFileURL) inputFormat=\(options.forcedInputFormatName ?? "-")"
        )
        var result = avformat_open_input(&self.formatCtx, urlString, inputFormat, &avOptions)
        av_dict_free(&avOptions)
        if result == AVError.eof.code {
            NSLog("KSPlayer: avformat_open_input eof code=\(result)")
            state = .finished
            delegate?.sourceDidFinished(generation: seekLock.withLock { seekGeneration })
            return
        }
        guard result == 0 else {
            NSLog("KSPlayer: avformat_open_input failed code=\(result)")
            error = .init(errorCode: .formatOpenInput, avErrorCode: result)
            avformat_close_input(&self.formatCtx)
            return
        }
        options.openTime = CACurrentMediaTime()
        options.videoStartupTiming.recordInputBytes(.openEnd, bytes: formatCtx.pointee.pb?.pointee.bytes_read)
        formatCtx.pointee.flags |= AVFMT_FLAG_GENPTS
        if options.nobuffer {
            formatCtx.pointee.flags |= AVFMT_FLAG_NOBUFFER
        }
        if let probesize = options.probesize {
            formatCtx.pointee.probesize = probesize
        }
        if let maxAnalyzeDuration = options.maxAnalyzeDuration {
            formatCtx.pointee.max_analyze_duration = maxAnalyzeDuration
        }
        NSLog(
            "KSPlayer: avformat_find_stream_info started probe=\(formatCtx.pointee.probesize) analyze=\(formatCtx.pointee.max_analyze_duration)"
        )
        result = avformat_find_stream_info(formatCtx, nil)
        guard result == 0 else {
            NSLog("KSPlayer: avformat_find_stream_info failed code=\(result)")
            error = .init(errorCode: .formatFindStreamInfo, avErrorCode: result)
            avformat_close_input(&self.formatCtx)
            return
        }
        // FIXME: hack, ffplay maybe should not use avio_feof() to test for the end
        formatCtx.pointee.pb?.pointee.eof_reached = 0
        let flags = formatCtx.pointee.iformat.pointee.flags
        maxFrameDuration = flags & AVFMT_TS_DISCONT == AVFMT_TS_DISCONT ? 10.0 : 3600.0
        options.findTime = CACurrentMediaTime()
        options.videoStartupTiming.recordInputBytes(.streamInfoEnd, bytes: formatCtx.pointee.pb?.pointee.bytes_read)
        options.formatName = String(cString: formatCtx.pointee.iformat.pointee.name)
        seekByBytes = Self.usesByteSeeking(formatFlags: flags, formatName: options.formatName,
            accurate: options.isAccurateSeek, prefersTimestampSeeking: options.prefersTimestampSeeking)
        startTime = Self.normalizedStartTime(formatCtx.pointee.start_time)
        videoClock.time = startTime
        audioClock.time = startTime
        duration = Self.normalizedDuration(formatCtx.pointee.duration)
        KSLog(
            level: .info,
            "Opened FFmpeg input format=\(options.formatName) streams=\(formatCtx.pointee.nb_streams) startTime=\(startTime.seconds) duration=\(duration) bitrate=\(formatCtx.pointee.bit_rate)"
        )
        NSLog(
            "KSPlayer: avformat_find_stream_info succeeded format=\(options.formatName) streams=\(formatCtx.pointee.nb_streams) duration=\(duration) bitrate=\(formatCtx.pointee.bit_rate)"
        )
        if duration > 0, formatCtx.pointee.bit_rate > 0 {
            fileSize = Double(formatCtx.pointee.bit_rate) * duration / 8
        } else {
            fileSize = 0
        }
        createCodec(formatCtx: formatCtx)
        let trackSummary = assetTracks
            .map { "id=\($0.trackID),type=\($0.mediaType.rawValue),enabled=\($0.isEnabled),codec=\($0.codecName),bitrate=\($0.bitRate),fps=\($0.nominalFrameRate)" }
            .joined(separator: ";")
        NSLog(
            "KSPlayer: tracks selected video=\(videoTrack == nil ? "no" : "yes") audio=\(audioTrack == nil ? "no" : "yes") all=[\(trackSummary)]"
        )
        if formatCtx.pointee.nb_chapters > 0 {
            chapters.removeAll()
            for i in 0 ..< formatCtx.pointee.nb_chapters {
                if let chapter = formatCtx.pointee.chapters[Int(i)]?.pointee {
                    let timeBase = Timebase(chapter.time_base)
                    let start = timeBase.cmtime(for: chapter.start).seconds
                    let end = timeBase.cmtime(for: chapter.end).seconds
                    let metadata = toDictionary(chapter.metadata)
                    let title = metadata["title"] ?? ""
                    chapters.append(Chapter(start: start, end: end, title: title))
                }
            }
        }

        if let outputURL = options.outputURL {
            startRecord(url: outputURL)
        }
        if videoTrack == nil, audioTrack == nil {
            state = .failed
        } else {
            state = .opened
            read()
        }
    }

    func startRecord(url: URL) {
        stopRecord()
        let filename = url.isFileURL ? url.path : url.absoluteString
        var ret = avformat_alloc_output_context2(&outputFormatCtx, nil, nil, filename)
        guard let outputFormatCtx, let formatCtx else {
            KSLog(NSError(errorCode: .formatOutputCreate, avErrorCode: ret))
            return
        }
        var index = 0
        var audioIndex: Int?
        var videoIndex: Int?
        let formatName = outputFormatCtx.pointee.oformat.pointee.name.flatMap { String(cString: $0) }
        for i in 0 ..< Int(formatCtx.pointee.nb_streams) {
            if let inputStream = formatCtx.pointee.streams[i] {
                let codecType = inputStream.pointee.codecpar.pointee.codec_type
                if [AVMEDIA_TYPE_AUDIO, AVMEDIA_TYPE_VIDEO, AVMEDIA_TYPE_SUBTITLE].contains(codecType) {
                    if codecType == AVMEDIA_TYPE_AUDIO {
                        if let audioIndex {
                            streamMapping[i] = audioIndex
                            continue
                        } else {
                            audioIndex = index
                        }
                    } else if codecType == AVMEDIA_TYPE_VIDEO {
                        if let videoIndex {
                            streamMapping[i] = videoIndex
                            continue
                        } else {
                            videoIndex = index
                        }
                    }
                    if let outStream = avformat_new_stream(outputFormatCtx, nil) {
                        streamMapping[i] = index
                        index += 1
                        avcodec_parameters_copy(outStream.pointee.codecpar, inputStream.pointee.codecpar)
                        if codecType == AVMEDIA_TYPE_SUBTITLE, formatName == "mp4" || formatName == "mov" {
                            outStream.pointee.codecpar.pointee.codec_id = AV_CODEC_ID_MOV_TEXT
                        }
                        if inputStream.pointee.codecpar.pointee.codec_id == AV_CODEC_ID_HEVC {
                            outStream.pointee.codecpar.pointee.codec_tag = CMFormatDescription.MediaSubType.hevc.rawValue.bigEndian
                        } else {
                            outStream.pointee.codecpar.pointee.codec_tag = 0
                        }
                    }
                }
            }
        }
        avio_open(&(outputFormatCtx.pointee.pb), filename, AVIO_FLAG_WRITE)
        ret = avformat_write_header(outputFormatCtx, nil)
        guard ret >= 0 else {
            KSLog(NSError(errorCode: .formatWriteHeader, avErrorCode: ret))
            avformat_close_input(&self.outputFormatCtx)
            return
        }
        outputPacket = av_packet_alloc()
    }

    private func createCodec(formatCtx: UnsafeMutablePointer<AVFormatContext>) {
        allPlayerItemTracks.removeAll()
        assetTracks.removeAll()
        videoAdaptation = nil
        videoTrack = nil
        audioTrack = nil
        videoAudioTracks.removeAll()
        assetTracks = (0 ..< Int(formatCtx.pointee.nb_streams)).compactMap { i in
            if let coreStream = formatCtx.pointee.streams[i] {
                coreStream.pointee.discard = AVDISCARD_ALL
                if let assetTrack = FFmpegAssetTrack(stream: coreStream) {
                    if assetTrack.mediaType == .subtitle {
                        if options.prefersTimestampSeeking {
                            // Sparse TS subtitle streams can have no start_time or a
                            // first cue much later than the movie's timeline origin.
                            assetTrack.startTime = startTime
                        }
                        let subtitle = SyncPlayerItemTrack<SubtitleFrame>(mediaType: .subtitle, frameCapacity: 255, options: options)
                        assetTrack.subtitle = subtitle
                        allPlayerItemTracks.append(subtitle)
                    }
                    assetTrack.seekByBytes = seekByBytes
                    return assetTrack
                }
            }
            return nil
        }
        var videoIndex: Int32 = -1
        if let subtitleID = options.initialEmbeddedSubtitleID(tracks: assetTracks.filter { $0.mediaType == .subtitle }) {
            for track in assetTracks where track.mediaType == .subtitle {
                track.isEnabled = track.trackID == subtitleID
            }
        }
        if !options.videoDisable {
            let videos = assetTracks.filter { $0.mediaType == .video }
            let wantedStreamNb: Int32
            if !videos.isEmpty, let index = options.wantedVideo(tracks: videos) {
                wantedStreamNb = videos[index].trackID
            } else {
                wantedStreamNb = -1
            }
            videoIndex = av_find_best_stream(formatCtx, AVMEDIA_TYPE_VIDEO, wantedStreamNb, -1, nil, 0)
            if let first = videos.first(where: { $0.trackID == videoIndex }) {
                first.isEnabled = true
                let rotation = first.rotation
                if rotation > 0, options.autoRotate {
                    options.hardwareDecode = false
                    if abs(rotation - 90) <= 1 {
                        options.videoFilters.append("transpose=clock")
                    } else if abs(rotation - 180) <= 1 {
                        options.videoFilters.append("hflip")
                        options.videoFilters.append("vflip")
                    } else if abs(rotation - 270) <= 1 {
                        options.videoFilters.append("transpose=cclock")
                    } else if abs(rotation) > 1 {
                        options.videoFilters.append("rotate=\(rotation)*PI/180")
                    }
                }
                naturalSize = abs(rotation - 90) <= 1 || abs(rotation - 270) <= 1 ? first.naturalSize.reverse : first.naturalSize
                options.process(assetTrack: first)
                let frameCapacity = options.videoFrameMaxCount(fps: first.nominalFrameRate, naturalSize: naturalSize, isLive: duration == 0)
                let track = options.syncDecodeVideo ? SyncPlayerItemTrack<VideoVTBFrame>(mediaType: .video, frameCapacity: frameCapacity, options: options) : AsyncPlayerItemTrack<VideoVTBFrame>(mediaType: .video, frameCapacity: frameCapacity, options: options)
                track.delegate = self
                allPlayerItemTracks.append(track)
                videoTrack = track
                if first.codecpar.codec_id != AV_CODEC_ID_MJPEG {
                    videoAudioTracks.append(track)
                }
                let bitRates = videos.map(\.bitRate).filter {
                    $0 > 0
                }
                if bitRates.count > 1, options.videoAdaptable {
                    let bitRateState = VideoAdaptationState.BitRateState(bitRate: first.bitRate, time: CACurrentMediaTime())
                    videoAdaptation = VideoAdaptationState(bitRates: bitRates.sorted(by: <), duration: duration, fps: first.nominalFrameRate, bitRateStates: [bitRateState])
                }
            }
        }

        let audios = assetTracks.filter { $0.mediaType == .audio }
        let wantedStreamNb: Int32
        if !audios.isEmpty, let index = options.wantedAudio(tracks: audios) {
            wantedStreamNb = audios[index].trackID
        } else {
            wantedStreamNb = -1
        }
        let index = av_find_best_stream(formatCtx, AVMEDIA_TYPE_AUDIO, wantedStreamNb, videoIndex, nil, 0)
        if let first = audios.first(where: {
            index > 0 ? $0.trackID == index : true
        }), first.codecpar.codec_id != AV_CODEC_ID_NONE {
            first.isEnabled = true
            options.process(assetTrack: first)
            // 音频要比较所有的音轨，因为truehd的fps是1200，跟其他的音轨差距太大了
            let fps = audios.map(\.nominalFrameRate).max() ?? 44
            let frameCapacity = options.audioFrameMaxCount(fps: fps, channelCount: Int(first.audioDescriptor?.audioFormat.channelCount ?? 2))
            let track = options.syncDecodeAudio ? SyncPlayerItemTrack<AudioFrame>(mediaType: .audio, frameCapacity: frameCapacity, options: options) : AsyncPlayerItemTrack<AudioFrame>(mediaType: .audio, frameCapacity: frameCapacity, options: options)
            track.delegate = self
            allPlayerItemTracks.append(track)
            audioTrack = track
            videoAudioTracks.append(track)
            isAudioStalled = false
        }
        allPlayerItemTracks.forEach { $0.timestampOrigin = startTime }
    }

    private func read() {
        readOperation = BlockOperation { [weak self] in
            guard let self else { return }
            Thread.current.name = (self.operationQueue.name ?? "") + "_read"
            Thread.current.stackSize = KSOptions.stackSize
            self.readThread()
        }
        readOperation?.queuePriority = .veryHigh
        readOperation?.qualityOfService = .userInteractive
        if let readOperation {
            operationQueue.addOperation(readOperation)
        }
    }

    private func readThread() {
        if state == .opened {
            if options.startPlayTime > 0 {
                let timestamp = startTime + CMTime(seconds: options.startPlayTime)
                let parameters = Self.initialSeekParameters(startTime: startTime,
                    position: options.startPlayTime, accurate: options.isAccurateSeek)
                let seekStartTime = CACurrentMediaTime()
                options.initialSeekStartTime = seekStartTime
                options.videoStartupTiming.recordInputBytes(.initialSeekStart, bytes: formatCtx?.pointee.pb?.pointee.bytes_read)
                let result = avformat_seek_file(formatCtx, -1, Int64.min,
                    parameters.timestamp, parameters.maximum, parameters.flags)
                options.initialSeekEndTime = CACurrentMediaTime()
                options.videoStartupTiming.recordInputBytes(.initialSeekEnd, bytes: formatCtx?.pointee.pb?.pointee.bytes_read)
                options.initialSeekResult = result
                audioClock.time = timestamp
                videoClock.time = timestamp
                // Demux seeks may land on an earlier keyframe. Apply the same
                // decoder discard boundary used by interactive accurate seeks.
                if result >= 0, options.isAccurateSeek {
                    allPlayerItemTracks.forEach { $0.prepareInitialSeek(time: options.startPlayTime) }
                }
                KSLog("start PlayTime: \(timestamp.seconds) spend Time: \(CACurrentMediaTime() - seekStartTime)")
            }
            state = .reading
        }
        allPlayerItemTracks.forEach { $0.decode() }
        var pacer = KSReadAheadPacer()
        while [MESourceState.paused, .seeking, .reading].contains(state) {
            if state == .paused {
                pacer.reset()
                condition.wait()
            }
            if state == .seeking {
                pacer.reset()
                guard let request = seekLock.withLock({ pendingSeek }) else { continue }
                let seekToTime = request.time
                let time = mainClock().time
                var increase = Int64(seekToTime + startTime.seconds - time.seconds)
                var seekFlags = options.seekFlags
                let timeStamp: Int64
                if seekByBytes {
                    seekFlags |= AVSEEK_FLAG_BYTE
                    if let bitRate = formatCtx?.pointee.bit_rate {
                        increase = increase * bitRate / 8
                    } else {
                        increase *= 180_000
                    }
                    var position = Int64(-1)
                    if position < 0 {
                        position = videoClock.position
                    }
                    if position < 0 {
                        position = audioClock.position
                    }
                    if position < 0 {
                        position = avio_tell(formatCtx?.pointee.pb)
                    }
                    timeStamp = position + increase
                } else {
                    increase *= Int64(AV_TIME_BASE)
                    timeStamp = Int64((seekToTime + startTime.seconds) * Double(AV_TIME_BASE))
                }
                // Accurate decoding needs a keyframe at/before the target.
                // avformat_seek_file may otherwise choose a later keyframe;
                // dropping pre-target decoded frames cannot repair that jump.
                let accurateTimestampSeek = options.isAccurateSeek && !seekByBytes
                let seekMin = accurateTimestampSeek ? Int64.min : (increase > 0 ? timeStamp - increase + 2 : Int64.min)
                let seekMax = accurateTimestampSeek ? timeStamp : (increase < 0 ? timeStamp - increase - 2 : Int64.max)
                // can not seek to key frame
                let seekStartTime = CACurrentMediaTime()
                #if DEBUG
                if options.seekDiagnostic != nil {
                    let id = String(request.id.uuidString.prefix(8))
                    options.diagnosticNativeSeek = request.diagnosticGeneration.map { ($0, id) }
                    options.seekDiagnostic?("nativeSeekStarted", ["id": id,
                        "generation": request.diagnosticGeneration.map(String.init) ?? "-", "target": String(seekToTime),
                        "targetAudioTrack": request.playingAudioTrackID.map { String(Int($0)) } ?? "-"])
                }
                #endif
                var result: Int32 = -1
                var readFrom = seekToTime
                if request.subtitlePrerollReady != nil || (request.pausedTimestampPreview && options.prefersTimestampSeeking) {
                    readFrom = max(0, seekToTime - 5)
                    let prerollTimestamp = Int64((readFrom + startTime.seconds) * Double(AV_TIME_BASE))
                    result = av_seek_frame(formatCtx, -1, prerollTimestamp, AVSEEK_FLAG_BACKWARD)
                }
                if result < 0 {
                    readFrom = seekToTime
                    result = options.prefersTimestampSeeking
                        ? av_seek_frame(formatCtx, -1, timeStamp, AVSEEK_FLAG_BACKWARD)
                        : avformat_seek_file(formatCtx, -1, seekMin, timeStamp, seekMax, seekFlags)
                }
//                var result = av_seek_frame(formatCtx, -1, timeStamp, seekFlags)
                // When seeking before the beginning of the file, and seeking fails,
                // try again without the backwards flag to make it seek to the
                // beginning.
                if result < 0, seekFlags & AVSEEK_FLAG_BACKWARD == AVSEEK_FLAG_BACKWARD {
                    KSLog("seek to \(seekToTime) failed. seekFlags remove BACKWARD")
                    options.seekFlags &= ~AVSEEK_FLAG_BACKWARD
                    seekFlags &= ~AVSEEK_FLAG_BACKWARD
                    result = avformat_seek_file(formatCtx, -1, seekMin, timeStamp, seekMax, seekFlags)
                }
                NSLog("KSPlayer seek target=\(seekToTime) timestampMode=\(options.prefersTimestampSeeking) result=\(result) elapsed=\(CACurrentMediaTime() - seekStartTime)")
                if state == .closed {
                    break
                }
                let succeeded = result >= 0
                let finished = seekLock.withLock {
                    // Track switches can submit the exact same paused timestamp.
                    guard pendingSeek?.id == request.id, state == .seeking else { return false }
                    audioSwitchRecovery = succeeded ? request.playingAudioTrackID.map {
                        AudioSwitchRecovery(id: request.id, track: $0, target: seekToTime)
                    } : nil
                    #if DEBUG
                    if options.seekDiagnostic != nil {
                        let id = String(request.id.uuidString.prefix(8))
                        currentReadSeekID = result >= 0 ? id : nil
                        currentReadSeekGeneration = result >= 0 ? request.diagnosticGeneration : nil
                        awaitingAudioSwitchVideoKey = result >= 0 && request.playingAudioTrackID != nil
                        seekReadWindow = result >= 0 ? SeekReadWindow(id: id, target: seekToTime) : nil
                        let audioID = assetTracks.first { $0.mediaType == .audio && $0.isEnabled }?.trackID
                        seekOutputDiagnostic = result >= 0 ? SeekOutputDiagnostic(id: id,
                            generation: request.diagnosticGeneration.map(String.init) ?? "-",
                            target: seekToTime, audioTrack: audioID) : nil
                    }
                    #endif
                    isSeek = true
                    activeSubtitlePreroll = succeeded ? request.subtitlePrerollReady.map { (seekToTime, $0) } : nil
                    // The first queue flush may already have installed the
                    // requested frame filter. Release it on failure so the
                    // next actual packets are not discarded up to that target.
                    allPlayerItemTracks.forEach { $0.seek(time: succeeded ? seekToTime : 0) }
                    if succeeded {
                        let targetTime = CMTime(seconds: seekToTime, preferredTimescale: time.timescale) + startTime
                        audioClock.time = targetTime
                        videoClock.time = targetTime
                        isAudioStalled = audioTrack == nil
                    }
                    pendingSeek = nil
                    state = .reading
                    return true
                }
                if finished {
                    #if DEBUG
                    options.seekDiagnostic?("demuxSeek", ["id": String(request.id.uuidString.prefix(8)),
                        "generation": request.diagnosticGeneration.map(String.init) ?? "-", "target": String(seekToTime),
                        "requestedReadFrom": String(readFrom), "originPTS": String(startTime.seconds),
                        "byteAfterSeek": String(avio_tell(formatCtx?.pointee.pb)), "result": String(result)])
                    #endif
                    DispatchQueue.main.async { request.completion(succeeded) }
                }
            } else if state == .reading {
                autoreleasepool {
                    _ = reading(pacer: &pacer)
                }
            }
        }
    }

    private func reading(pacer: inout KSReadAheadPacer) -> Int32 {
        let packet = Packet()
        guard let corePacket = packet.corePacket else {
            return 0
        }
        let startup = options.videoStartupTiming.snapshot
        let startupGeneration = startup.generation
        let readStart = CACurrentMediaTime()
        let pacing = (!isFirst && !isSeek) ? options.readAheadBytesPerSecond?() : nil
        let bytesBefore = pacing == nil ? nil : formatCtx?.pointee.pb?.pointee.bytes_read
        let readResult = av_read_frame(formatCtx, corePacket)
        let readEnd = CACurrentMediaTime()
        options.videoStartupTiming.recordWork(.demuxRead, start: readStart, end: readEnd, generation: startupGeneration)
        if state == .closed {
            return 0
        }
        if startup.samples[.acceptedFrame] == nil {
            options.videoStartupTiming.recordInputBytes(.preAcceptedRead, bytes: formatCtx?.pointee.pb?.pointee.bytes_read,
                                                        time: readEnd, generation: startupGeneration)
        }
        let bytesAfter = pacing == nil ? nil : formatCtx?.pointee.pb?.pointee.bytes_read
        let bytes = (bytesAfter ?? 0) - (bytesBefore ?? 0)
        defer {
            // Schedule only between packets. The urgent path discards any
            // outstanding delay as soon as a seek or low-water refill starts.
            if pacing != nil, readResult == 0, state == .reading {
                let delay = pacer.delay(bytes: bytes, elapsed: CACurrentMediaTime() - readStart,
                                        rate: options.readAheadBytesPerSecond?())
                if delay > 0 { Thread.sleep(forTimeInterval: delay) }
            } else {
                pacer.reset()
            }
        }
        if readResult == 0 {
            if let outputFormatCtx, let formatCtx {
                let index = Int(corePacket.pointee.stream_index)
                if let outputIndex = streamMapping[index],
                   let inputTb = formatCtx.pointee.streams[index]?.pointee.time_base,
                   let outputTb = outputFormatCtx.pointee.streams[outputIndex]?.pointee.time_base,
                   let outputPacket
                {
                    av_packet_ref(outputPacket, corePacket)
                    outputPacket.pointee.stream_index = Int32(outputIndex)
                    av_packet_rescale_ts(outputPacket, inputTb, outputTb)
                    outputPacket.pointee.pos = -1
                    let ret = av_interleaved_write_frame(outputFormatCtx, outputPacket)
                    if ret < 0 {
                        KSLog("can not av_interleaved_write_frame")
                    }
                }
            }
            if corePacket.pointee.size <= 0 {
                return 0
            }
            let first = assetTracks.first { $0.trackID == corePacket.pointee.stream_index }
            if readPacketLogCount < 16 {
                NSLog(
                    "KSPlayer: av_read_frame packet stream=\(corePacket.pointee.stream_index) media=\(first?.mediaType.rawValue ?? "-") enabled=\(first?.isEnabled.description ?? "-") size=\(corePacket.pointee.size) pts=\(corePacket.pointee.pts) dts=\(corePacket.pointee.dts) pos=\(corePacket.pointee.pos) flags=\(corePacket.pointee.flags)"
                )
                readPacketLogCount += 1
            }
            if let first, first.isEnabled {
                packet.assetTrack = first
                if first.mediaType == .video || first.mediaType == .audio {
                    packet.audioSwitchSeekID = seekLock.withLock { audioSwitchRecovery?.id }
                }
                #if DEBUG
                recordSeekPacket(packet, track: first)
                #endif
                if first.mediaType == .video {
                    if options.readVideoTime == 0 {
                        options.readVideoTime = CACurrentMediaTime()
                    }
                    let putStart = CACurrentMediaTime()
                    options.videoStartupTiming.recordPacket(media: "video", time: putStart, bytes: Int(packet.size),
                        pts: packet.seconds, keyFrame: packet.isKeyFrame, generation: startupGeneration)
                    videoTrack?.putPacket(packet: packet)
                    options.videoStartupTiming.recordWork(.videoPutPacket, start: putStart,
                        end: CACurrentMediaTime(), generation: startupGeneration)
                } else if first.mediaType == .audio {
                    #if DEBUG
                    let mediaTime = packet.seconds - startTime.seconds
                    if let delay = options.audioPacketSupplyDelayForTesting?(first.trackID, mediaTime), delay > 0 {
                        Thread.sleep(forTimeInterval: delay)
                    }
                    if options.seekDiagnostic != nil, let context = seekLock.withLock({ () -> SeekOutputDiagnostic? in
                        guard let trace = seekOutputDiagnostic, trace.audioTrack == first.trackID, !trace.loggedAudioPacket else { return nil }
                        seekOutputDiagnostic?.loggedAudioPacket = true
                        return trace
                    }) {
                        options.seekDiagnostic?("firstAudioPacket", ["id": context.id, "generation": context.generation,
                            "track": String(first.trackID), "time": String(mediaTime), "byte": String(packet.position)])
                    }
                    #endif
                    if options.readAudioTime == 0 {
                        options.readAudioTime = CACurrentMediaTime()
                    }
                    let putStart = CACurrentMediaTime()
                    options.videoStartupTiming.recordPacket(media: "audio", time: putStart, bytes: Int(packet.size),
                        pts: packet.seconds, keyFrame: packet.isKeyFrame, generation: startupGeneration)
                    audioTrack?.putPacket(packet: packet)
                    options.videoStartupTiming.recordWork(.audioPutPacket, start: putStart,
                        end: CACurrentMediaTime(), generation: startupGeneration)
                } else {
                    first.subtitle?.putPacket(packet: packet)
                }
                if let scan = activeSubtitlePreroll, first.mediaType != .subtitle,
                   corePacket.pointee.dts != Int64.min,
                   (first.timebase.cmtime(for: corePacket.pointee.dts) - startTime).seconds >= scan.time + 0.25 {
                    finishSubtitlePreroll()
                }
            }
        } else {
            NSLog(
                "KSPlayer: av_read_frame ended result=\(readResult) feof=\(avio_feof(formatCtx?.pointee.pb)) position=\(avio_tell(formatCtx?.pointee.pb)) state=\(state) loggedPackets=\(readPacketLogCount) videoPackets=\(videoTrack?.packetCount ?? -1) videoFrames=\(videoTrack?.frameCount ?? -1) audioPackets=\(audioTrack?.packetCount ?? -1) audioFrames=\(audioTrack?.frameCount ?? -1)"
            )
            if readResult == AVError.eof.code || avio_feof(formatCtx?.pointee.pb) > 0 {
                #if DEBUG
                finishSeekReadWindow(reason: "eof")
                #endif
                finishSubtitlePreroll()
                if options.isLoopPlay, allPlayerItemTracks.allSatisfy({ !$0.isLoopModel }) {
                    allPlayerItemTracks.forEach { $0.isLoopModel = true }
                    _ = av_seek_frame(formatCtx, -1, startTime.value, AVSEEK_FLAG_BACKWARD)
                } else {
                    seekLock.withLock {
                        // The read can return EOF after a new seek has already
                        // been queued. Leave that seek for the demux loop.
                        guard state == .reading else { return }
                        allPlayerItemTracks.forEach { $0.isEndOfFile = true }
                        state = .finished
                    }
                }
            } else {
                //                        if IS_AVERROR_INVALIDDATA(readResult)
                error = .init(errorCode: .readFrame, avErrorCode: readResult)
            }
        }
        return readResult
    }

    private func finishSubtitlePreroll() {
        guard let ready = activeSubtitlePreroll?.ready else { return }
        activeSubtitlePreroll = nil
        #if DEBUG
        options.seekDiagnostic?("subtitlePrerollReady", ["id": seekLock.withLock({ seekOutputDiagnostic?.id }) ?? "-"])
        #endif
        DispatchQueue.main.async { ready() }
    }

    #if DEBUG
    private func recordSeekPacket(_ packet: Packet, track: FFmpegAssetTrack) {
        if track.mediaType != .subtitle {
            packet.seekDiagnosticID = currentReadSeekID
            packet.seekDiagnosticGeneration = currentReadSeekGeneration
        }
        if awaitingAudioSwitchVideoKey, track.mediaType == .video, packet.isKeyFrame, let id = currentReadSeekID {
            awaitingAudioSwitchVideoKey = false
            options.seekDiagnostic?("firstVideoKeyPacket", ["id": id,
                "generation": currentReadSeekGeneration.map(String.init) ?? "-", "track": String(track.trackID),
                "pts": String(packet.seconds), "time": String(packet.seconds - startTime.seconds), "byte": String(packet.position)])
        }
        guard var window = seekReadWindow else { return }
        packet.seekDiagnosticID = window.id
        window.packets += 1
        if packet.position >= 0 {
            if window.firstByte == nil { window.firstByte = packet.position }
            window.lastByte = packet.position
        }
        let time = packet.seconds - startTime.seconds
        window.lastTime = time
        if track.mediaType == .subtitle || window.packets == 1 || (track.mediaType == .video && !window.firstVideoSeen) {
            options.seekDiagnostic?(track.mediaType == .subtitle ? "subtitlePacket" : "firstPacket",
                ["id": window.id, "generation": currentReadSeekGeneration.map(String.init) ?? "-", "media": track.mediaType.rawValue, "track": String(track.trackID),
                "pts": String(packet.seconds), "time": String(time), "byte": String(packet.position),
                "key": String(packet.isKeyFrame)])
        }
        if track.mediaType == .video { window.firstVideoSeen = true }
        seekReadWindow = window
        if window.packets >= 1_200 || (track.mediaType == .video && time >= window.target + 1) {
            finishSeekReadWindow(reason: "sampleLimit")
        }
    }

    private func finishSeekReadWindow(reason: String) {
        guard let window = seekReadWindow else { return }
        options.seekDiagnostic?("readWindow", ["id": window.id, "reason": reason,
            "generation": currentReadSeekGeneration.map(String.init) ?? "-",
            "packets": String(window.packets), "lastTime": window.lastTime.map { String($0) } ?? "-",
            "firstByte": window.firstByte.map { String($0) } ?? "-", "lastByte": window.lastByte.map { String($0) } ?? "-"])
        seekReadWindow = nil
    }
    #endif

    private func pause() {
        if state == .reading {
            state = .paused
        }
    }

    private func resume() {
        if state == .paused {
            state = .reading
            condition.signal()
        }
    }
}

// MARK: MediaPlayback

extension MEPlayerItem: MediaPlayback {
    var seekable: Bool {
        guard let formatCtx else {
            return false
        }
        var seekable = true
        if let ioContext = formatCtx.pointee.pb {
            seekable = ioContext.pointee.seekable > 0
        }
        return seekable
    }

    public func prepareToPlay() {
        state = .opening
        openOperation = BlockOperation { [weak self] in
            guard let self else { return }
            Thread.current.name = (self.operationQueue.name ?? "") + "_open"
            Thread.current.stackSize = KSOptions.stackSize
            self.openThread()
        }
        openOperation?.queuePriority = .veryHigh
        openOperation?.qualityOfService = .userInteractive
        if let openOperation {
            operationQueue.addOperation(openOperation)
        }
    }

    public func shutdown() {
        guard state != .closed else { return }
        state = .closed
        av_packet_free(&outputPacket)
        stopRecord()
        // 故意循环引用。等结束了。才释放
        let didClose = options.mediaItemDidClose
        let closeOperation = BlockOperation {
            Thread.current.name = (self.operationQueue.name ?? "") + "_close"
            self.allPlayerItemTracks.forEach { $0.shutdown() }
            KSLog("清空formatCtx")
            // 自定义的协议才会av_class为空
            if let formatCtx = self.formatCtx, (formatCtx.pointee.flags & AVFMT_FLAG_CUSTOM_IO) != 0, let opaque = formatCtx.pointee.pb.pointee.opaque {
                let value = Unmanaged<AbstractAVIOContext>.fromOpaque(opaque).takeRetainedValue()
                value.close()
            }
            // 不要自己来释放pb。不然第二次播放同一个url会出问题
//            self.formatCtx?.pointee.pb = nil
            self.formatCtx?.pointee.interrupt_callback.opaque = nil
            self.formatCtx?.pointee.interrupt_callback.callback = nil
            avformat_close_input(&self.formatCtx)
            avformat_close_input(&self.outputFormatCtx)
            self.duration = 0
            self.closeOperation = nil
            self.operationQueue.cancelAllOperations()
            didClose?()
        }
        closeOperation.queuePriority = .veryHigh
        closeOperation.qualityOfService = .userInteractive
        if let readOperation {
            readOperation.cancel()
            closeOperation.addDependency(readOperation)
        } else if let openOperation {
            openOperation.cancel()
            closeOperation.addDependency(openOperation)
        }
        operationQueue.addOperation(closeOperation)
        condition.signal()
        if options.syncDecodeVideo || options.syncDecodeAudio {
            DispatchQueue.global().async { [weak self] in
                self?.allPlayerItemTracks.forEach { $0.shutdown() }
            }
        }
        self.closeOperation = closeOperation
    }

    func stopRecord() {
        if let outputFormatCtx {
            av_write_trailer(outputFormatCtx)
        }
    }

    public func seek(time: TimeInterval, completion: @escaping ((Bool) -> Void)) {
        seek(time: time, pausedTimestampPreview: false, subtitlePrerollReady: nil, completion: completion)
    }

    func seek(time: TimeInterval, pausedTimestampPreview: Bool, subtitlePrerollReady: (@MainActor @Sendable () -> Void)?,
              playingAudioTrackID: Int32? = nil, requestID: UUID = UUID(),
              completion: @escaping ((Bool) -> Void)) {
        // Releasing buffered 4K frames/packets can take multiple display frames.
        // Keep that work off the gesture/main thread and serialize submissions.
        var request = SeekRequest(id: requestID, time: time, pausedTimestampPreview: pausedTimestampPreview,
            subtitlePrerollReady: subtitlePrerollReady, playingAudioTrackID: playingAudioTrackID, completion: completion)
        #if DEBUG
        request.diagnosticGeneration = options.seekDiagnosticGeneration
        #endif
        let submitted = request
        seekQueue.async { [weak self] in self?.performSeek(submitted) }
    }

    func ownsEnd(generation: UInt64) -> Bool {
        seekLock.withLock {
            seekGeneration == generation && pendingSeek == nil && state != .closed
        }
    }

    func hasCommittedAudioSwitch(id: UUID) -> Bool {
        seekLock.withLock { audioSwitchRecovery?.id == id && pendingSeek == nil }
    }

    private func performSeek(_ request: SeekRequest) {
        let previous = seekLock.withLock {
            let previous = state
            switch previous {
            case .reading, .paused, .finished, .seeking:
                seekGeneration &+= 1
                audioSwitchRecovery = nil
                #if DEBUG
                seekOutputDiagnostic = nil
                #endif
                pendingSeek = request
                state = .seeking
                if previous == .reading || previous == .paused {
                    allPlayerItemTracks.forEach { $0.seek(time: request.time) }
                }
            default: break
            }
            return previous
        }
        switch previous {
        case .reading, .paused:
            condition.broadcast()
        case .finished:
            read()
        case .seeking: break
        default:
            DispatchQueue.main.async { request.completion(false) }
        }
    }
}

extension MEPlayerItem: CodecCapacityDelegate {
    func codecDidChangeCapacity() {
        let (recovery, waitingForDemux) = seekLock.withLock { (audioSwitchRecovery, pendingSeek?.playingAudioTrackID != nil) }
        guard !waitingForDemux else { return }
        var loadingState = options.playable(capacitys: videoAudioTracks, isFirst: isFirst, isSeek: isSeek)
        var recoveryReason = loadingState.isPlayable ? "steadyBuffer" : "steadyBufferPending"
        let decoded = recovery?.waiting == true ? decodedAudioSwitchQueues(for: recovery) : nil
        let earlyBlocker = recovery.flatMap { decoded?.blocker(at: $0.target) }
        if let recovery, let decoded {
            let missingOutput = decoded.missingOutput(at: recovery.target,
                audioEnded: audioTrack.map { $0.isEndOfFile && $0.packetCount == 0 } ?? true,
                videoEnded: videoTrack.map { $0.isEndOfFile && $0.packetCount == 0 } ?? true)
            let ready = missingOutput == nil && (loadingState.isPlayable || earlyBlocker == nil)
            recoveryReason = missingOutput ?? (loadingState.isPlayable ? "steadyBuffer" : earlyBlocker ?? "decodedAudioSwitchReserve")
            if ready != loadingState.isPlayable {
                loadingState = LoadingState(loadedTime: loadingState.loadedTime, progress: ready ? 100 : loadingState.progress,
                    packetCount: loadingState.packetCount, frameCount: loadingState.frameCount,
                    isEndOfFile: loadingState.isEndOfFile, isPlayable: ready,
                    isFirst: loadingState.isFirst, isSeek: loadingState.isSeek)
            }
            // A concurrent seek must never consume this seek's readiness.
            guard seekLock.withLock({
                guard audioSwitchRecovery?.id == recovery.id, pendingSeek == nil else { return false }
                if loadingState.isPlayable { audioSwitchRecovery?.waiting = false }
                return true
            }) else { return }
        }
        #if DEBUG
        if options.seekDiagnostic != nil,
           let context = seekLock.withLock({ () -> SeekOutputDiagnostic? in
               guard let trace = seekOutputDiagnostic, !trace.loggedPlayable,
                     trace.bufferBlocker != recoveryReason,
                     recovery == nil || trace.id == recovery.map({ String($0.id.uuidString.prefix(8)) }),
                     decoded != nil || (trace.loggedAudioPacket && (loadingState.isPlayable || loadingState.frameCount >= 2)) else { return nil }
               seekOutputDiagnostic?.bufferBlocker = recoveryReason
               seekOutputDiagnostic?.loggedPlayable = loadingState.isPlayable
               return trace
           }) {
            let queues = decoded ?? decodedAudioSwitchQueues(for: nil)
            var fields = ["id": context.id, "generation": context.generation, "reason": recoveryReason,
                "track": context.audioTrack.map { String(Int($0)) } ?? "-", "target": String(context.target),
                "frames": String(loadingState.frameCount), "bufferSeconds": String(loadingState.loadedTime),
                "preferredSeconds": String(options.preferredForwardBufferDuration), "earlyBlocker": earlyBlocker ?? "-"]
            fields.merge(queues.audio.fields(prefix: "audio", target: context.target)) { _, new in new }
            fields.merge(queues.video.fields(prefix: "video", target: context.target)) { _, new in new }
            fields["audioPackets"] = audioTrack.map { String($0.packetCount) }
            fields["videoPackets"] = videoTrack.map { String($0.packetCount) }
            let waitEvent = decoded == nil ? "bufferWaitWithDecodedFrames" : "audioSwitchBufferWait"
            options.seekDiagnostic?(loadingState.isPlayable ? "playableAfterSeek" : waitEvent, fields)
        }
        #endif
        if isFirst, loadingState.isPlayable {
            recordStartupCapacity(.firstPlayable)
        }
        delegate?.sourceDidChange(loadingState: loadingState)
        if loadingState.isPlayable {
            isFirst = false
            isSeek = false
            let watermarks = options.readAheadWatermarks?()
                ?? (high: options.maxBufferDuration, low: options.maxBufferDuration / 2)
            if loadingState.loadedTime > watermarks.high {
                adaptableVideo(loadingState: loadingState)
                pause()
            } else if loadingState.loadedTime < watermarks.low {
                resume()
            }
        } else {
            resume()
            adaptableVideo(loadingState: loadingState)
        }
    }

    private func decodedAudioSwitchQueues(for recovery: AudioSwitchRecovery?) -> AudioSwitchDecodedQueues {
        let origin = startTime.seconds
        let audio = audioTrack?.outputRenderQueue.diagnosticSnapshot(limit: 256) { frame -> DecodedInterval? in
            guard frame.numberOfSamples > 0,
                  recovery.map({ frame.audioSwitchSeekID == $0.id && frame.decodedTrackID == $0.track }) ?? true else { return nil }
            return DecodedInterval(start: frame.cmtime.seconds - origin,
                duration: Double(frame.numberOfSamples) / frame.audioFormat.sampleRate)
        }
        let video = videoTrack?.outputRenderQueue.diagnosticSnapshot(limit: 256) { frame -> DecodedInterval? in
            guard frame.corePixelBuffer != nil,
                  recovery.map({ frame.audioSwitchSeekID == $0.id }) ?? true else { return nil }
            let duration = frame.timebase.cmtime(for: frame.duration).seconds
            return DecodedInterval(start: frame.cmtime.seconds - origin, duration: duration > 0 ? duration : 1 / Double(frame.fps))
        }
        return AudioSwitchDecodedQueues(
            audio: DecodedReserve(count: audio?.count ?? 0, intervals: audio?.values.compactMap { $0 } ?? []),
            video: DecodedReserve(count: video?.count ?? 0, intervals: video?.values.compactMap { $0 } ?? []))
    }

    func codecDidFinished(track: some CapacityProtocol) {
        if track.mediaType == .audio {
            isAudioStalled = true
        }
        let generation = seekLock.withLock { seekGeneration }
        let drained = videoAudioTracks.allSatisfy { $0.isEndOfFile && $0.frameCount == 0 && $0.packetCount == 0 }
        if drained, ownsEnd(generation: generation) {
            if isFirst, !hasDisplayedVideoFrame {
                let trackSummary = videoAudioTracks
                    .map { "\($0.mediaType.rawValue):eof=\($0.isEndOfFile),frames=\($0.frameCount),packets=\($0.packetCount)" }
                    .joined(separator: ";")
                KSLog(
                    level: .warning,
                    "FFmpeg reached EOF before first frame state=\(state) duration=\(duration) startTime=\(startTime.seconds) tracks=[\(trackSummary)] bytesRead=\(dynamicInfo.bytesRead)"
                )
            }
            delegate?.sourceDidFinished(generation: generation)
            timer.fireDate = Date.distantFuture
            if options.isLoopPlay {
                isAudioStalled = audioTrack == nil
                audioTrack?.isLoopModel = false
                videoTrack?.isLoopModel = false
                if state == .finished {
                    seek(time: 0) { _ in }
                }
            }
        }
    }

    private func adaptableVideo(loadingState: LoadingState) {
        if options.videoDisable || videoAdaptation == nil || loadingState.isEndOfFile || loadingState.isSeek || state == .seeking {
            return
        }
        guard let track = videoTrack else {
            return
        }
        videoAdaptation?.loadedCount = track.packetCount + track.frameCount
        videoAdaptation?.currentPlaybackTime = currentPlaybackTime
        videoAdaptation?.isPlayable = loadingState.isPlayable
        guard let (oldBitRate, newBitrate) = options.adaptable(state: videoAdaptation), oldBitRate != newBitrate,
              let newFFmpegAssetTrack = assetTracks.first(where: { $0.mediaType == .video && $0.bitRate == newBitrate })
        else {
            return
        }
        assetTracks.first { $0.mediaType == .video && $0.bitRate == oldBitRate }?.isEnabled = false
        newFFmpegAssetTrack.isEnabled = true
        findBestAudio(videoTrack: newFFmpegAssetTrack)
        let bitRateState = VideoAdaptationState.BitRateState(bitRate: newBitrate, time: CACurrentMediaTime())
        videoAdaptation?.bitRateStates.append(bitRateState)
        delegate?.sourceDidChange(oldBitRate: oldBitRate, newBitrate: newBitrate)
    }

    private func findBestAudio(videoTrack: FFmpegAssetTrack) {
        guard videoAdaptation != nil, let first = assetTracks.first(where: { $0.mediaType == .audio && $0.isEnabled }) else {
            return
        }
        let index = av_find_best_stream(formatCtx, AVMEDIA_TYPE_AUDIO, -1, videoTrack.trackID, nil, 0)
        if index != first.trackID {
            first.isEnabled = false
            assetTracks.first { $0.mediaType == .audio && $0.trackID == index }?.isEnabled = true
        }
    }
}

extension MEPlayerItem: OutputRenderSourceDelegate {
    func mainClock() -> KSClock {
        isAudioStalled ? videoClock : audioClock
    }

    public func setVideo(time: CMTime, position: Int64) {
//        print("[video] video interval \(CACurrentMediaTime() - videoClock.lastMediaTime) video diff \(time.seconds - videoClock.time.seconds)")
        videoClock.time = time
        videoClock.position = position
        videoDisplayCount += 1
        hasDisplayedVideoFrame = true
        let diff = videoClock.lastMediaTime - lastVideoDisplayTime
        if diff > 1 {
            dynamicInfo.displayFPS = Double(videoDisplayCount) / diff
            videoDisplayCount = 0
            lastVideoDisplayTime = videoClock.lastMediaTime
        }
    }

    func setAudioClockRunning(_ running: Bool) {
        seekLock.withLock {
            guard audioClockRunning != running else { return }
            audioClockRunning = running
            audioClockEpoch &+= 1
        }
    }

    public func setAudio(time: CMTime, position: Int64) {
        let epoch = seekLock.withLock { audioClockRunning ? audioClockEpoch : nil }
        // Render callbacks may already be in flight while pause or seek stops output.
        // They must not overwrite the target clock, including after a quick resume.
        runOnMainThread {
            let accepted = self.seekLock.withLock {
                guard self.audioClockRunning, epoch == self.audioClockEpoch else { return false }
                self.audioClock.time = time
                self.audioClock.position = position
                return true
            }
            guard !accepted else { return }
            #if DEBUG
            if self.options.seekDiagnostic != nil,
               let diagnostic = self.seekLock.withLock({ self.seekOutputDiagnostic }), !diagnostic.loggedPCM,
               abs(time.seconds - self.startTime.seconds - diagnostic.target) > 0.5 {
                self.options.seekDiagnostic?("audioClockDropped", ["id": diagnostic.id,
                    "time": String(time.seconds - self.startTime.seconds), "target": String(diagnostic.target)])
            }
            #endif
        }
    }

    public func getVideoOutputRender(force: Bool) -> VideoVTBFrame? {
        guard let videoTrack else {
            return nil
        }
        let recoveryID = seekLock.withLock { audioSwitchRecovery?.id }
        if let recoveryID {
            while videoTrack.getOutputRender(where: { frame, _ in frame.audioSwitchSeekID != recoveryID }) != nil {}
        }
        var type: ClockProcessType = force ? .next : .remain
        let predicate: ((VideoVTBFrame, Int) -> Bool)? = force ? nil : { [weak self] frame, count -> Bool in
            guard let self else { return true }
            (self.dynamicInfo.audioVideoSyncDiff, type) = self.options.videoClockSync(main: self.mainClock(), nextVideoTime: frame.seconds, fps: Double(frame.fps), frameCount: count)
            return type != .remain
        }
        let frame = videoTrack.getOutputRender(where: predicate)
        switch type {
        case .remain:
            break
        case .next:
            break
        case .dropNextFrame:
            if videoTrack.getOutputRender(where: nil) != nil {
                dynamicInfo.droppedVideoFrameCount += 1
            }
        case .flush:
            let count = videoTrack.outputRenderQueue.count
            videoTrack.outputRenderQueue.flush()
            dynamicInfo.droppedVideoFrameCount += UInt32(count)
        case .seek:
            videoTrack.outputRenderQueue.flush()
            videoTrack.seekTime = mainClock().time.seconds
        case .dropNextPacket:
            if let videoTrack = videoTrack as? AsyncPlayerItemTrack {
                let packet = videoTrack.packetQueue.pop { item, _ -> Bool in
                    !item.isKeyFrame
                }
                if packet != nil {
                    dynamicInfo.droppedVideoPacketCount += 1
                }
            }
        case .dropGOPPacket:
            if let videoTrack = videoTrack as? AsyncPlayerItemTrack {
                var packet: Packet? = nil
                repeat {
                    packet = videoTrack.packetQueue.pop { item, _ -> Bool in
                        !item.isKeyFrame
                    }
                    if packet != nil {
                        dynamicInfo.droppedVideoPacketCount += 1
                    }
                } while packet != nil
            }
        }
        if frame != nil { recordStartupCapacity(.firstOutput) }
        return frame
    }

    private func recordStartupCapacity(_ phase: KSVideoStartupTiming.CapacityPhase) {
        let startup = options.videoStartupTiming.snapshot
        guard startup.capacities[phase] == nil else { return }
        let tracks = videoAudioTracks.map {
            KSVideoStartupTiming.CapacitySample(media: $0.mediaType == .video ? "video" : "audio",
                packets: $0.packetCount, frames: $0.frameCount, maximumFrames: $0.frameMaxCount, fps: $0.fps)
        }
        options.videoStartupTiming.recordCapacity(phase, time: CACurrentMediaTime(),
            tracks: tracks, generation: startup.generation)
    }

    private func getCurrentAudioFrame() -> AudioFrame? {
        while let frame = audioTrack?.getOutputRender(where: nil) {
            let current = seekLock.withLock {
                if pendingSeek?.playingAudioTrackID != nil { return false }
                guard let recovery = audioSwitchRecovery else { return true }
                return frame.audioSwitchSeekID == recovery.id && frame.decodedTrackID == recovery.track
            }
            if current { return frame }
        }
        return nil
    }

    public func getAudioOutputRender() -> AudioFrame? {
        let frame = getCurrentAudioFrame()
        #if DEBUG
        if options.seekDiagnostic != nil, let context = seekLock.withLock({ () -> SeekOutputDiagnostic? in
            guard let trace = seekOutputDiagnostic, !trace.loggedPull else { return nil }
            seekOutputDiagnostic?.loggedPull = true
            return trace
        }) {
            options.seekDiagnostic?("audioOutputPull", ["id": context.id, "generation": context.generation,
                "frameTrack": frame?.decodedTrackID.map { String(Int($0)) } ?? "-"])
        }
        #endif
        if let frame {
            if frame.numberOfSamples > 0 {
                let firstPCMCallback: ((TimeInterval) -> Void)? = seekLock.withLock {
                    guard !didReportFirstAudioPCM else { return nil }
                    didReportFirstAudioPCM = true
                    return options.audioFirstPCMRendered
                }
                if let firstPCMCallback {
                    firstPCMCallback(CACurrentMediaTime())
                }
            }
            #if DEBUG
            if let id = frame.decodedTrackID, frame.numberOfSamples > 0 {
                options.audioPCMDequeued?(id, (frame.cmtime - startTime).seconds, CACurrentMediaTime())
                if options.seekDiagnostic != nil, let context = seekLock.withLock({ () -> SeekOutputDiagnostic? in
                    guard let state = seekOutputDiagnostic, !state.loggedPCM, state.audioTrack == id else { return nil }
                    seekOutputDiagnostic?.loggedPCM = true
                    return state
                }) {
                    options.seekDiagnostic?("firstPCMDequeued", ["id": context.id, "generation": context.generation, "track": String(id),
                        "pts": String((frame.cmtime - startTime).seconds)])
                }
            }
            #endif
            SubtitleModel.audioRecognizes.first {
                $0.isEnabled
            }?.append(frame: frame)
            return frame
        } else {
            return nil
        }
    }
}

struct DecodedInterval {
    let start: TimeInterval
    let end: TimeInterval

    init?(start: TimeInterval, duration: TimeInterval) {
        guard start.isFinite, duration.isFinite, duration > 0 else { return nil }
        self.start = start
        end = start + duration
    }
}

struct DecodedReserve {
    let count: Int
    let intervals: [DecodedInterval]

    func contiguous(at target: TimeInterval) -> (start: TimeInterval, end: TimeInterval)? {
        // Ignore pre-target frames, allow rounding across adjacent timestamps.
        let tolerance = 0.006
        guard let index = intervals.firstIndex(where: { $0.end > target }) else { return nil }
        let start = intervals[index].start
        var end = intervals[index].end
        for frame in intervals.dropFirst(index + 1) {
            guard frame.start <= end + tolerance else { break }
            end = max(end, frame.end)
        }
        return (start, end)
    }

    #if DEBUG
    func fields(prefix: String, target: TimeInterval) -> [String: String] {
        let interval = contiguous(at: target)
        return ["\(prefix)Queued": String(count), "\(prefix)MatchedFrames": String(intervals.count),
            "\(prefix)StartPTS": interval.map { String($0.start) } ?? "-",
            "\(prefix)EndPTS": interval.map { String($0.end) } ?? "-",
            "\(prefix)StartDelta": interval.map { String($0.start - target) } ?? "-",
            "\(prefix)CoversTarget": String(interval.map { $0.start <= target && target < $0.end } ?? false),
            "\(prefix)DecodedSeconds": interval.map { String(max(0, $0.end - max(target, $0.start))) } ?? "0"]
    }
    #endif
}

struct AudioSwitchDecodedQueues {
    let audio: DecodedReserve
    let video: DecodedReserve

    func missingOutput(at target: TimeInterval, audioEnded: Bool, videoEnded: Bool) -> String? {
        if !audioEnded, audio.contiguous(at: target) == nil { return "newAudioMissing" }
        if !videoEnded, video.contiguous(at: target) == nil { return "presentableVideoMissing" }
        return nil
    }

    func blocker(at target: TimeInterval) -> String? {
        let minimumReserve = 0.25
        guard let a = audio.contiguous(at: target) else { return "newAudioMissing" }
        guard let v = video.contiguous(at: target) else { return "presentableVideoMissing" }
        guard v.start - target <= minimumReserve else { return "videoStartsAfterTargetWindow" }
        guard a.start - target <= minimumReserve else { return "audioStartsAfterTargetWindow" }
        let alignedStart = max(target, a.start, v.start)
        if a.end - max(target, a.start) < minimumReserve || a.end <= alignedStart { return "newAudioDecodedReserve" }
        if v.end - max(target, v.start) < minimumReserve || v.end <= alignedStart { return "videoDecodedReserve" }
        return nil
    }
}

extension AbstractAVIOContext {
    func getContext() -> UnsafeMutablePointer<AVIOContext> {
        // 需要持有ioContext，不然会被释放掉,等到shutdown在清空
        avio_alloc_context(av_malloc(Int(bufferSize)), bufferSize, writable ? 1 : 0, Unmanaged.passRetained(self).toOpaque()) { opaque, buffer, size -> Int32 in
            let value = Unmanaged<AbstractAVIOContext>.fromOpaque(opaque!).takeUnretainedValue()
            let ret = value.read(buffer: buffer, size: size)
            return Int32(ret)
        } _: { opaque, buffer, size -> Int32 in
            let value = Unmanaged<AbstractAVIOContext>.fromOpaque(opaque!).takeUnretainedValue()
            let ret = value.write(buffer: buffer, size: size)
            return Int32(ret)
        } _: { opaque, offset, whence -> Int64 in
            let value = Unmanaged<AbstractAVIOContext>.fromOpaque(opaque!).takeUnretainedValue()
            if whence == AVSEEK_SIZE {
                return value.fileSize()
            }
            return value.seek(offset: offset, whence: whence)
        }
    }
}
