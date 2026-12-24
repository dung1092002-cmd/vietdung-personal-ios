import Foundation

@MainActor
final class ExpressiveScorePlayer: ObservableObject {
    static let shared = ExpressiveScorePlayer()

    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var activeScoreId: String? = nil
    @Published private(set) var currentMeasure: Int = 1
    @Published var speedScale: Double = 1.0
    @Published var handMode: Int = 0 // 0=Both, 1=RH, 2=LH
    @Published var usePedal: Bool = true

    private var timer: Timer?
    private var currentScore: CompiledPianoScore?
    private weak var engineRef: PianoPracticeEngine?
    private var startUptime: Double = 0
    private var anchorSec: Double = 0
    private var lastPlayedSec: Double = 0
    private var lastNowPlayingPush: Double = 0
    private var nextEventIdx: Int = 0
    private var nextPedalIdx: Int = 0
    private var activeNotes: [UInt8: Double] = [:]

    func togglePlay(_ score: CompiledPianoScore, startMeasure: Int = 1, engine: PianoPracticeEngine) {
        if isPlaying && activeScoreId == score.id && startMeasure <= 1 {
            stop()
            return
        }
        play(score, startMeasure: startMeasure, engine: engine)
    }

    func play(_ score: CompiledPianoScore, startMeasure: Int = 1, engine: PianoPracticeEngine) {
        stop()
        engine.stopDemo()
        if !BackgroundAudioCoordinator.shared.mixWithOtherApps {
            IOSCleanMusicPlayer.shared.pause()
        }
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: false)
        currentScore = score
        engineRef = engine
        activeScoreId = score.id

        let m = score.measures.first { $0.measureNumber == startMeasure } ?? score.measures.first
        anchorSec = m?.startSec ?? 0
        lastPlayedSec = anchorSec
        currentMeasure = m?.measureNumber ?? 1
        startUptime = ProcessInfo.processInfo.systemUptime
        lastNowPlayingPush = 0

        rewindIndices(to: anchorSec)
        activeNotes.removeAll()
        isPlaying = true
        isPaused = false
        bindRemoteControls(score: score)
        BackgroundAudioCoordinator.shared.publishNowPlaying(
            title: score.title, subtitle: "Việt Dũng Piano • \(score.composer)",
            duration: score.totalSec, elapsed: anchorSec, isPlaying: true
        )
        scheduleTimer()
    }

    func pause() {
        guard isPlaying else { return }
        timer?.invalidate(); timer = nil
        if let eng = engineRef {
            for n in activeNotes.keys {
                eng.emitPreviewSoundOff(note: n)
                eng.setPreviewVisualNote(n, velocity: nil)
            }
            eng.emitPreviewSustainPedal(false)
        }
        activeNotes.removeAll()
        anchorSec = lastPlayedSec
        isPlaying = false
        isPaused = true
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: lastPlayedSec, isPlaying: false)
    }

    func resume() {
        guard isPaused, let score = currentScore, engineRef != nil else { return }
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: false)
        if !BackgroundAudioCoordinator.shared.mixWithOtherApps { IOSCleanMusicPlayer.shared.pause() }
        rewindIndices(to: anchorSec)
        startUptime = ProcessInfo.processInfo.systemUptime
        isPlaying = true
        isPaused = false
        BackgroundAudioCoordinator.shared.publishNowPlaying(
            title: score.title, subtitle: "Việt Dũng Piano • \(score.composer)",
            duration: score.totalSec, elapsed: anchorSec, isPlaying: true
        )
        scheduleTimer()
    }

    func stop() {
        timer?.invalidate(); timer = nil
        if let eng = engineRef {
            for n in activeNotes.keys {
                eng.emitPreviewSoundOff(note: n)
                eng.setPreviewVisualNote(n, velocity: nil)
            }
            eng.emitPreviewSustainPedal(false)
            eng.stopAllPlaybackAndNotes()
        }
        activeNotes.removeAll()
        isPlaying = false
        isPaused = false
        activeScoreId = nil
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: 0, isPlaying: false)
    }

    private func rewindIndices(to sec: Double) {
        guard let score = currentScore else { return }
        nextEventIdx = 0
        while nextEventIdx < score.events.count && score.events[nextEventIdx].startSec < sec - 0.005 { nextEventIdx += 1 }
        nextPedalIdx = 0
        while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec < sec - 0.005 { nextPedalIdx += 1 }
    }

    private func bindRemoteControls(score: CompiledPianoScore) {
        BackgroundAudioCoordinator.shared.bindActiveControls(
            onPlay: { [weak self] in self?.resume() },
            onPause: { [weak self] in self?.pause() },
            onToggle: { [weak self] in guard let self else { return }; self.isPlaying ? self.pause() : self.resume() },
            onSeek: { [weak self] target in
                guard let self, let eng = self.engineRef else { return }
                let clamped = max(0, min(score.totalSec, target))
                let m = score.measures.first { clamped >= $0.startSec && clamped < $0.endSec }?.measureNumber ?? 1
                self.play(score, startMeasure: m, engine: eng)
            }
        )
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.012, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.onTick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func onTick() {
        guard isPlaying, let score = currentScore, let eng = engineRef else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - startUptime
        let sec = anchorSec + elapsed * min(1.5, max(0.4, speedScale))
        lastPlayedSec = sec

        if usePedal {
            while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec <= sec {
                eng.emitPreviewSustainPedal(score.pedals[nextPedalIdx].down)
                nextPedalIdx += 1
            }
        } else {
            eng.emitPreviewSustainPedal(false)
        }

        while nextEventIdx < score.events.count && score.events[nextEventIdx].startSec <= sec {
            let ev = score.events[nextEventIdx]
            nextEventIdx += 1
            if handMode == 1 && !ev.isRightHand { continue }
            if handMode == 2 && ev.isRightHand { continue }
            eng.emitPreviewSoundOn(note: ev.midiNote, velocity: ev.velocity)
            eng.setPreviewVisualNote(ev.midiNote, velocity: ev.velocity)
            let endT = ev.startSec + ev.durationSec
            if let existing = activeNotes[ev.midiNote] { activeNotes[ev.midiNote] = max(existing, endT) }
            else { activeNotes[ev.midiNote] = endT }
        }

        let finished = activeNotes.filter { $0.value <= sec }.map(\.key)
        for n in finished {
            activeNotes.removeValue(forKey: n)
            eng.emitPreviewSoundOff(note: n)
            eng.setPreviewVisualNote(n, velocity: nil)
        }

        if let hit = score.measures.first(where: { sec >= $0.startSec && sec < $0.endSec }),
           hit.measureNumber != currentMeasure { currentMeasure = hit.measureNumber }

        if now - lastNowPlayingPush >= 1.0 {
            lastNowPlayingPush = now
            BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: sec, isPlaying: true)
        }

        if sec >= score.totalSec + 0.9 { stop() }
    }
}
