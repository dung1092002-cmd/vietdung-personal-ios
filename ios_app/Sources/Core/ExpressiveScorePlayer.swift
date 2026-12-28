import Foundation

@MainActor
final class ExpressiveScorePlayer: ObservableObject {
    static let shared = ExpressiveScorePlayer()

    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var activeScoreId: String? = nil
    @Published private(set) var currentMeasure: Int = 1
    @Published private(set) var playheadSec: Double = 0
    @Published private(set) var activeScoreTitle: String = ""
    @Published var speedScale: Double = 1.0 {
        didSet {
            let clamped = min(1.5, max(0.4, speedScale))
            if clamped != speedScale { speedScale = clamped; return }
            if isPlaying {
                let now = ProcessInfo.processInfo.systemUptime
                anchorSec += (now - startUptime) * min(1.5, max(0.4, oldValue))
                lastPlayedSec = anchorSec; playheadSec = anchorSec; startUptime = now
            }
        }
    }
    @Published var urtextMode: Bool = false
    @Published var handMode: Int = 0 // 0=Both, 1=RH, 2=LH
    @Published var usePedal: Bool = true
    @Published var muteAudio: Bool = false
    @Published var metronomeEnabled: Bool = false
    @Published var steadyPracticeMode: Bool = false {
        didSet {
            guard oldValue != steadyPracticeMode, let base = rawExpressiveScore else { return }
            currentScore = steadyPracticeMode ? IOSPianoHumanizer.toSteadyPractice(base) : base
            if isPlaying, let eng = engineRef { play(base, startMeasure: currentMeasure, engine: eng) }
        }
    }
    @Published var transposeSemitones: Int = 0 {
        didSet {
            let clamped = min(6, max(-6, transposeSemitones))
            if clamped != transposeSemitones { transposeSemitones = clamped; return }
            if oldValue != clamped { releaseActiveNotesOnly() }
        }
    }
    @Published var loopRange: ClosedRange<Int>? = nil
    var currentScoreRef: CompiledPianoScore? { currentScore }

    private var timer: Timer?
    private var rawExpressiveScore: CompiledPianoScore?
    private var currentScore: CompiledPianoScore?
    private weak var engineRef: PianoPracticeEngine?
    private var startUptime: Double = 0, anchorSec: Double = 0, lastPlayedSec: Double = 0, lastNowPlayingPush: Double = 0
    private var nextEventIdx: Int = 0, nextPedalIdx: Int = 0, lastClickBeat: Int = -1
    private var activeNotes: [UInt8: Double] = [:]

    func togglePlay(_ score: CompiledPianoScore, startMeasure: Int? = nil, engine: PianoPracticeEngine) {
        if isPlaying && activeScoreId == score.id && startMeasure == nil { stop(); return }
        play(score, startMeasure: startMeasure, engine: engine)
    }

    func play(_ score: CompiledPianoScore, startMeasure: Int? = nil, engine: PianoPracticeEngine) {
        stop(); engine.stopDemo()
        if !BackgroundAudioCoordinator.shared.mixWithOtherApps { IOSCleanMusicPlayer.shared.pause() }
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: false)
        rawExpressiveScore = score
        let effective = steadyPracticeMode ? IOSPianoHumanizer.toSteadyPractice(score) : score
        currentScore = effective; engineRef = engine
        activeScoreId = score.id; activeScoreTitle = score.title
        let m: MeasureTimeline? = startMeasure.map { sm in effective.measures.first { $0.measureNumber == sm } ?? effective.measures.first } ?? effective.measures.first
        anchorSec = startMeasure != nil ? (m?.startSec ?? 0.0) : 0.0
        lastPlayedSec = anchorSec; playheadSec = anchorSec; currentMeasure = m?.measureNumber ?? 1
        startUptime = ProcessInfo.processInfo.systemUptime; lastNowPlayingPush = 0; lastClickBeat = -1
        rewindIndices(to: anchorSec); activeNotes.removeAll(); isPlaying = true; isPaused = false
        bindRemoteControls(score: score)
        BackgroundAudioCoordinator.shared.publishNowPlaying(title: score.title, subtitle: "Việt Dũng Piano • \(score.composer)", duration: effective.totalSec, elapsed: anchorSec, isPlaying: true)
        scheduleTimer()
    }

    func pause() {
        guard isPlaying else { return }
        timer?.invalidate(); timer = nil; releaseActiveNotesOnly(); engineRef?.emitPreviewSustainPedal(false)
        anchorSec = lastPlayedSec; isPlaying = false; isPaused = true
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: lastPlayedSec, isPlaying: false)
    }

    func resume() {
        guard isPaused, let score = currentScore, engineRef != nil else { return }
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: false)
        if !BackgroundAudioCoordinator.shared.mixWithOtherApps { IOSCleanMusicPlayer.shared.pause() }
        rewindIndices(to: anchorSec); startUptime = ProcessInfo.processInfo.systemUptime; lastClickBeat = -1
        isPlaying = true; isPaused = false
        BackgroundAudioCoordinator.shared.publishNowPlaying(title: score.title, subtitle: "Việt Dũng Piano • \(score.composer)", duration: score.totalSec, elapsed: anchorSec, isPlaying: true)
        scheduleTimer()
    }

    func stop() {
        timer?.invalidate(); timer = nil
        if let eng = engineRef { releaseActiveNotesOnly(); eng.emitPreviewSustainPedal(false); eng.stopAllPlaybackAndNotes() }
        activeNotes.removeAll(); isPlaying = false; isPaused = false
        activeScoreId = nil; activeScoreTitle = ""; playheadSec = 0; lastClickBeat = -1
        BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: 0, isPlaying: false)
    }

    func seek(measure: Int) {
        guard let base = rawExpressiveScore ?? currentScore, let eng = engineRef else { return }
        play(base, startMeasure: max(0, measure), engine: eng)
    }

    private func releaseActiveNotesOnly() {
        if let eng = engineRef {
            for n in activeNotes.keys {
                eng.emitPreviewSoundOff(note: n)
                eng.setPreviewVisualNote(n, velocity: nil)
            }
        }
        activeNotes.removeAll()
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
        let sec = anchorSec + (now - startUptime) * min(1.5, max(0.4, speedScale))
        lastPlayedSec = sec
        playheadSec = sec

        if let rng = loopRange, let endM = score.measures.last(where: { $0.measureNumber == rng.upperBound }), sec >= endM.endSec {
            play(rawExpressiveScore ?? score, startMeasure: rng.lowerBound, engine: eng)
            return
        }

        if usePedal {
            while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec <= sec {
                let d = score.pedals[nextPedalIdx].down
                if muteAudio { eng.sustainPedalDown = d } else { eng.emitPreviewSustainPedal(d) }
                nextPedalIdx += 1
            }
        } else if eng.sustainPedalDown {
            if muteAudio { eng.sustainPedalDown = false } else { eng.emitPreviewSustainPedal(false) }
        }

        var tickCoalesce: [UInt8: (vel: UInt8, endT: Double)] = [:]
        while nextEventIdx < score.events.count && score.events[nextEventIdx].startSec <= sec {
            let ev = score.events[nextEventIdx]
            nextEventIdx += 1
            if handMode == 1 && !ev.isRightHand { continue }
            if handMode == 2 && ev.isRightHand { continue }
            let outMidi = UInt8(min(108, max(21, Int(ev.midiNote) + transposeSemitones)))
            let endT = ev.startSec + ev.durationSec
            if let prev = tickCoalesce[outMidi] {
                tickCoalesce[outMidi] = (max(prev.vel, ev.velocity), max(prev.endT, endT))
            } else {
                tickCoalesce[outMidi] = (ev.velocity, endT)
            }
        }
        for (outMidi, info) in tickCoalesce {
            if !muteAudio { eng.emitPreviewSoundOn(note: outMidi, velocity: info.vel) }
            eng.setPreviewVisualNote(outMidi, velocity: info.vel)
            activeNotes[outMidi] = max(activeNotes[outMidi] ?? 0, info.endT)
        }

        let finished = activeNotes.filter { $0.value <= sec }.map(\.key)
        for n in finished {
            activeNotes.removeValue(forKey: n)
            if !muteAudio { eng.emitPreviewSoundOff(note: n) }
            eng.setPreviewVisualNote(n, velocity: nil)
        }

        if let hit = score.measures.first(where: { sec >= $0.startSec && sec < $0.endSec }) {
            if hit.measureNumber != currentMeasure { currentMeasure = hit.measureNumber }
            if metronomeEnabled && hit.endSec > hit.startSec {
                let frac = min(1.0, max(0.0, (sec - hit.startSec) / (hit.endSec - hit.startSec)))
                let beat = hit.startBeat + frac * (hit.endBeat - hit.startBeat)
                let bi = Int(floor(beat + 0.001))
                if bi > lastClickBeat {
                    lastClickBeat = bi
                    let localBeat = Int(floor(beat - hit.startBeat + 0.001))
                    eng.synth.playMetronomeClick(strong: localBeat == 0)
                }
            }
        }

        if now - lastNowPlayingPush >= 1.0 {
            lastNowPlayingPush = now
            BackgroundAudioCoordinator.shared.updateNowPlayingTime(elapsed: sec, isPlaying: true)
        }
        if sec >= score.totalSec + 0.9 { stop() }
    }
}
