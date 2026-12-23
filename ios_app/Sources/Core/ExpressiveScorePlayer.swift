import Foundation

@MainActor
final class ExpressiveScorePlayer: ObservableObject {
    @Published private(set) var isPlaying: Bool = false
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
        currentScore = score
        engineRef = engine
        activeScoreId = score.id

        let m = score.measures.first { $0.measureNumber == startMeasure } ?? score.measures.first
        anchorSec = m?.startSec ?? 0
        currentMeasure = m?.measureNumber ?? 1
        startUptime = ProcessInfo.processInfo.systemUptime

        nextEventIdx = 0
        while nextEventIdx < score.events.count && score.events[nextEventIdx].startSec < anchorSec - 0.005 {
            nextEventIdx += 1
        }
        nextPedalIdx = 0
        while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec < anchorSec - 0.005 {
            nextPedalIdx += 1
        }
        activeNotes.removeAll()
        isPlaying = true

        timer = Timer.scheduledTimer(withTimeInterval: 0.012, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onTick()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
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
        activeScoreId = nil
    }

    private func onTick() {
        guard isPlaying, let score = currentScore, let eng = engineRef else { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - startUptime
        let sec = anchorSec + elapsed * min(1.5, max(0.4, speedScale))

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
            if let existing = activeNotes[ev.midiNote] {
                activeNotes[ev.midiNote] = max(existing, endT)
            } else {
                activeNotes[ev.midiNote] = endT
            }
        }

        let finished = activeNotes.filter { $0.value <= sec }.map(\.key)
        for n in finished {
            activeNotes.removeValue(forKey: n)
            eng.emitPreviewSoundOff(note: n)
            eng.setPreviewVisualNote(n, velocity: nil)
        }

        if let hit = score.measures.first(where: { sec >= $0.startSec && sec < $0.endSec }),
           hit.measureNumber != currentMeasure {
            currentMeasure = hit.measureNumber
        }

        if sec >= score.totalSec + 0.9 {
            stop()
        }
    }
}
