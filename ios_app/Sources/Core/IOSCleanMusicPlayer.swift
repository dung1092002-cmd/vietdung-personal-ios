import Foundation
import os.lock
#if canImport(AVFoundation)
import AVFoundation
import CoreMedia
#endif

/// Background-capable clean stereo music player (.mp4/.m4a/.mp3/.wav) with live A/B anti-clipping DSP.
@MainActor
final class IOSCleanMusicPlayer: ObservableObject {
    static let shared = IOSCleanMusicPlayer()
    static let sampleRate: Double = 44_100.0
    private static let maxFrames = 44_100 * 60 * 12

    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var trackTitle: String = ""
    @Published private(set) var durationSeconds: Double = 0
    @Published private(set) var positionSeconds: Double = 0
    @Published private(set) var lastError: String? = nil
    @Published private(set) var peakInDb: Float = -96
    @Published private(set) var peakOutDb: Float = -96
    @Published private(set) var gainReductionDb: Float = 0

    @Published var antiClipEnabled: Bool = true { didSet { dsp.antiClipEnabled = antiClipEnabled } }
    @Published var preampDb: Float = -4.5 { didSet { dsp.preampDb = preampDb } }
    @Published var profile: IOSHeadphoneEqProfile = .sonyWf1000Xm5 { didSet { dsp.profile = profile } }

    let dsp = IOSCleanAudioDsp(sampleRate: 44_100.0)
    private let stateLock: UnsafeMutablePointer<os_unfair_lock_s>
    private let cursorPtr: UnsafeMutablePointer<Int>
    private let playingFlagPtr: UnsafeMutablePointer<Bool>
    private let pcmBufPtr: UnsafeMutablePointer<UnsafePointer<Float>?>
    private let pcmCountPtr: UnsafeMutablePointer<Int>
    private var retainedSamples: [Float] = []
    private var uiTimer: Timer?

    #if canImport(AVFoundation)
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    #endif

    private init() {
        stateLock = .allocate(capacity: 1); stateLock.initialize(to: os_unfair_lock_s())
        cursorPtr = .allocate(capacity: 1); cursorPtr.initialize(to: 0)
        playingFlagPtr = .allocate(capacity: 1); playingFlagPtr.initialize(to: false)
        pcmBufPtr = .allocate(capacity: 1); pcmBufPtr.initialize(to: nil)
        pcmCountPtr = .allocate(capacity: 1); pcmCountPtr.initialize(to: 0)
        setupEngine()
    }

    deinit {
        #if canImport(AVFoundation)
        engine.stop()
        #endif
        pcmCountPtr.deinitialize(count: 1); pcmCountPtr.deallocate()
        pcmBufPtr.deinitialize(count: 1); pcmBufPtr.deallocate()
        playingFlagPtr.deinitialize(count: 1); playingFlagPtr.deallocate()
        cursorPtr.deinitialize(count: 1); cursorPtr.deallocate()
        stateLock.deinitialize(count: 1); stateLock.deallocate()
    }

    var hasTrack: Bool { !retainedSamples.isEmpty }
    func bundledSampleUrl() -> URL? {
        Bundle.main.url(forResource: "khong_dang_sample", withExtension: "mp4", subdirectory: "Music")
            ?? Bundle.main.url(forResource: "khong_dang_sample", withExtension: "mp4")
    }

    func loadAndOptionallyPlay(url: URL, title: String, autoPlay: Bool) async {
        stop(); isLoading = true; lastError = nil
        let decoded = await Task.detached(priority: .userInitiated) { Self.decodeAudioFile(url: url) }.value
        isLoading = false
        switch decoded {
        case let .success(samples):
            commitDecodedSamples(samples, title: title, autoPlay: autoPlay)
        case let .failure(err): lastError = "Chưa giải mã được tệp nhạc: \(err.localizedDescription)"
        }
    }

    private func commitDecodedSamples(_ samples: [Float], title: String, autoPlay: Bool) {
        os_unfair_lock_lock(stateLock)
        retainedSamples = samples; pcmCountPtr.pointee = samples.count
        pcmBufPtr.pointee = samples.withUnsafeBufferPointer { $0.baseAddress }; cursorPtr.pointee = 0
        os_unfair_lock_unlock(stateLock)
        dsp.reset(); trackTitle = title; durationSeconds = Double(samples.count / 2) / Self.sampleRate; positionSeconds = 0
        if autoPlay { play() }
    }

    func play() {
        guard !retainedSamples.isEmpty else { return }
        if !BackgroundAudioCoordinator.shared.mixWithOtherApps {
            ExpressiveScorePlayer.shared.pause()
        }
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: false)
        BackgroundAudioCoordinator.shared.bindActiveControls(
            onPlay: { [weak self] in self?.play() },
            onPause: { [weak self] in self?.pause() },
            onToggle: { [weak self] in guard let self else { return }; self.isPlaying ? self.pause() : self.play() },
            onSeek: { [weak self] sec in self?.seek(seconds: sec) }
        )
        #if canImport(AVFoundation)
        if !engine.isRunning { try? engine.start() }
        #endif
        os_unfair_lock_lock(stateLock)
        let totalFrames = pcmCountPtr.pointee / 2
        if cursorPtr.pointee >= totalFrames { cursorPtr.pointee = 0; dsp.reset() }
        playingFlagPtr.pointee = true
        os_unfair_lock_unlock(stateLock)
        isPlaying = true
        BackgroundAudioCoordinator.shared.publishNowPlaying(
            title: trackTitle.isEmpty ? "Trình phát nhạc Sạch" : trackTitle,
            subtitle: antiClipEnabled ? "Việt Dũng • Chống rè Sạch (-3 dBFS)" : "Việt Dũng • Âm gốc",
            duration: durationSeconds, elapsed: positionSeconds, isPlaying: true
        )
        startUiTimer()
    }

    func pause() {
        os_unfair_lock_lock(stateLock); playingFlagPtr.pointee = false; os_unfair_lock_unlock(stateLock)
        isPlaying = false
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: positionSeconds, isPlaying: false)
    }

    func stop() {
        os_unfair_lock_lock(stateLock); playingFlagPtr.pointee = false; cursorPtr.pointee = 0; os_unfair_lock_unlock(stateLock)
        dsp.reset(); isPlaying = false; positionSeconds = 0
        uiTimer?.invalidate(); uiTimer = nil
        peakInDb = -96; peakOutDb = -96; gainReductionDb = 0
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: 0, isPlaying: false)
    }

    func seek(seconds: Double) {
        guard !retainedSamples.isEmpty else { return }
        os_unfair_lock_lock(stateLock)
        let maxF = max(0, (pcmCountPtr.pointee / 2) - 1)
        cursorPtr.pointee = max(0, min(maxF, Int(seconds * Self.sampleRate)))
        os_unfair_lock_unlock(stateLock)
        dsp.reset()
        positionSeconds = max(0, min(durationSeconds, seconds))
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: positionSeconds, isPlaying: isPlaying)
    }

    private func setupEngine() {
        #if canImport(AVFoundation)
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 2) else { return }
        let lck = stateLock; let curP = cursorPtr; let playP = playingFlagPtr
        let bufP = pcmBufPtr; let cntP = pcmCountPtr; let dspRef = dsp

        let node = AVAudioSourceNode(format: fmt) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            guard abl.count >= 2,
                  let outL = abl[0].mData?.assumingMemoryBound(to: Float.self),
                  let outR = abl[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            os_unfair_lock_lock(lck)
            let playing = playP.pointee; let start = curP.pointee
            let totalSamples = cntP.pointee; let rawPtr = bufP.pointee
            let totalFrames = totalSamples / 2
            guard playing, let samples = rawPtr, start < totalFrames else {
                outL.update(repeating: 0, count: frames); outR.update(repeating: 0, count: frames)
                if start >= totalFrames && totalFrames > 0 { playP.pointee = false }
                os_unfair_lock_unlock(lck)
                return noErr
            }
            let readFrames = min(frames, totalFrames - start)
            curP.pointee = start + readFrames
            if curP.pointee >= totalFrames { playP.pointee = false }
            os_unfair_lock_unlock(lck)

            dspRef.processBlock(samples: samples, sampleCount: totalSamples, startFrame: start, frames: readFrames, outL: outL, outR: outR)
            if readFrames < frames {
                (outL + readFrames).update(repeating: 0, count: frames - readFrames)
                (outR + readFrames).update(repeating: 0, count: frames - readFrames)
            }
            return noErr
        }
        sourceNode = node; engine.attach(node); engine.connect(node, to: engine.mainMixerNode, format: fmt)
        #endif
    }

    private func startUiTimer() {
        uiTimer?.invalidate()
        let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                os_unfair_lock_lock(self.stateLock)
                let playing = self.playingFlagPtr.pointee; let cur = self.cursorPtr.pointee
                os_unfair_lock_unlock(self.stateLock)
                self.positionSeconds = Double(cur) / Self.sampleRate
                let tel = self.dsp.telemetry()
                self.peakInDb = tel.inDb; self.peakOutDb = tel.outDb; self.gainReductionDb = tel.grDb
                if self.isPlaying && !playing {
                    self.isPlaying = false
                    self.uiTimer?.invalidate(); self.uiTimer = nil
                    BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: self.positionSeconds, isPlaying: false)
                }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        uiTimer = t
    }

    private nonisolated static func decodeAudioFile(url: URL) -> Result<[Float], Error> {
        #if canImport(AVFoundation)
        do {
            let asset = AVURLAsset(url: url)
            guard let track = asset.tracks(withMediaType: .audio).first else {
                throw NSError(domain: "VD2Music", code: 404, userInfo: [NSLocalizedDescriptionKey: "Tệp không có luồng âm thanh."])
            }
            let reader = try AVAssetReader(asset: asset)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: true,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
            output.alwaysCopiesSampleData = false
            reader.add(output)
            guard reader.startReading() else { throw reader.error ?? NSError(domain: "VD2Music", code: 500, userInfo: [NSLocalizedDescriptionKey: "Không đọc được tệp."]) }

            var floats: [Float] = []
            floats.reserveCapacity(44_100 * 2 * 30)
            let maxFloats = maxFrames * 2
            while floats.count < maxFloats, let sbuf = output.copyNextSampleBuffer() {
                guard let block = CMSampleBufferGetDataBuffer(sbuf) else { continue }
                let byteLen = CMBlockBufferGetDataLength(block)
                guard byteLen >= 4 else { continue }
                let chunkFloats = min(byteLen / 4, maxFloats - floats.count)
                var chunk = [Float](repeating: 0, count: chunkFloats)
                chunk.withUnsafeMutableBytes { raw in
                    if let base = raw.baseAddress {
                        _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: chunkFloats * 4, destination: base)
                    }
                }
                floats.append(contentsOf: chunk)
            }
            reader.cancelReading()
            return floats.count >= 2 ? .success(floats) : .failure(NSError(domain: "VD2Music", code: 422, userInfo: [NSLocalizedDescriptionKey: "Tệp âm thanh rỗng."]))
        } catch { return .failure(error) }
        #else
        return .failure(NSError(domain: "VD2Music", code: 501, userInfo: [NSLocalizedDescriptionKey: "Thiếu AVFoundation."]))
        #endif
    }
}
