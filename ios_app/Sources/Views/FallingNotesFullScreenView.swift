import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct FallingNotesFullScreenView: View {
    @ObservedObject var piano: PianoPracticeEngine
    let score: CompiledPianoScore
    let initialMeasure: Int
    @Environment(\.dismiss) private var dismiss

    @State private var isPlaying: Bool = false
    @State private var waitMode: Bool = false
    @State private var usePedal: Bool = true
    @State private var metronomeOn: Bool = false
    @State private var countInOn: Bool = false
    @State private var steadyPracticeMode: Bool = false
    @State private var muteGuideAudio: Bool = false
    @State private var showNoteLabels: Bool = true
    @State private var handFilter: FallingHandFilter = .both
    @State private var speedScale: Double = 1.0
    @State private var transpose: Int = 0
    @State private var loopA: Int? = nil
    @State private var loopB: Int? = nil
    @State private var playheadSec: Double = -0.9
    @State private var lastTickDate: Date? = nil
    @State private var triggeredIds: Set<Int> = []
    @State private var activeAutoNoteEnds: [UInt8: Double] = [:]
    @State private var satisfiedWaitNotes: Set<UInt8> = []
    @State private var nextPedalIdx: Int = 0
    @State private var lastClickBeat: Int = -1
    @State private var countInLeft: Int = 0
    @State private var countInAccumSec: Double = 0
    @State private var currentMeasure: Int = 1
    @State private var pedalVisualDown: Bool = false
    @State private var transientHint: String? = nil

    private let lookaheadSec: Double = 3.6
    private var activeScore: CompiledPianoScore {
        steadyPracticeMode ? IOSPianoHumanizer.toSteadyPractice(score) : score
    }

    var body: some View {
        let curScore = activeScore
        let bars = WaterfallTimelineGeometry.buildBars(score: curScore, handFilter: handFilter, transpose: transpose)
        let totalSec = max(1.0, curScore.totalSec + 1.4)
        let hudState = IOSWaterfallExpressionEvaluator.evaluate(score: curScore, playheadSec: playheadSec, speedScale: speedScale, steadyMode: steadyPracticeMode)
        let denom = max(0.5, curScore.totalSec)
        let lStart = loopA.flatMap { a in curScore.measures.first(where: { $0.measureNumber == a }).map { min(1, max(0, $0.startSec / denom)) } }
        let lEnd = loopB.flatMap { b in curScore.measures.first(where: { $0.measureNumber == b }).map { min(1, max(0, $0.endSec / denom)) } }

        ZStack {
            AppllamaTokens.Primitive.studioRow2.ignoresSafeArea()
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                GeometryReader { geo in
                    let w = max(320, geo.size.width); let h = max(300, geo.size.height)
                    let isPortrait = h > w || w < 780
                    let topBarH: CGFloat = isPortrait ? 132 : 88
                    let keyH: CGFloat = min(148, max(106, h * 0.21))
                    let fallH = max(120, h - topBarH - keyH)

                    VStack(spacing: 0) {
                        FallingNotesHeaderBar(
                            title: curScore.title, baseBpm: curScore.baseBpm, totalMeasures: curScore.totalMeasures,
                            currentMeasure: currentMeasure, playheadSec: max(0, playheadSec), totalScoreSec: curScore.totalSec,
                            loopStartFrac: lStart, loopEndFrac: lEnd, hudState: hudState, transientHint: transientHint,
                            isPortrait: isPortrait, isPlaying: isPlaying,
                            muteGuideAudio: $muteGuideAudio, handFilter: $handFilter, speedScale: $speedScale,
                            transpose: $transpose, loopA: $loopA, loopB: $loopB,
                            usePedal: $usePedal, metronomeOn: $metronomeOn, countInOn: $countInOn,
                            waitMode: $waitMode, steadyPracticeMode: $steadyPracticeMode, showNoteLabels: $showNoteLabels,
                            onExit: { stopAndSilence(); dismiss() },
                            onTogglePlay: { togglePlay() },
                            onStepMeasure: { d in seekMeasure(currentMeasure + d, score: curScore, bars: bars, autoStart: isPlaying) },
                            onSeekFraction: { f in seekFraction(f, score: curScore, bars: bars) },
                            onLoopB: { let firstM = curScore.measures.first?.measureNumber ?? 1; if loopA == nil { loopA = firstM }; loopB = max(loopA ?? firstM, currentMeasure); seekMeasure(loopA ?? firstM, score: curScore, bars: bars, autoStart: true) },
                            onMuteToggle: { if muteGuideAudio { silenceAutoNotesOnly() } },
                            onSteadyModeToggle: {
                                let nextScore = activeScore
                                let nextBars = WaterfallTimelineGeometry.buildBars(score: nextScore, handFilter: handFilter, transpose: transpose)
                                transientHint = steadyPracticeMode ? "Chế độ Đều nhịp tập: giữ tempo ổn định" : "Chế độ Biểu diễn: đầy đủ sắc thái pp..ff & nhịp rit./rubato"
                                seekMeasure(currentMeasure, score: nextScore, bars: nextBars, autoStart: isPlaying)
                            }
                        ).frame(height: topBarH)

                        WaterfallFallingStageCanvasView(
                            score: curScore, bars: bars, hudState: hudState,
                            playheadSec: playheadSec, lookaheadSec: lookaheadSec,
                            transpose: transpose, countInLeft: countInLeft,
                            pedalVisualDown: pedalVisualDown, showNoteLabels: showNoteLabels,
                            width: w, fallH: fallH
                        )
                        WaterfallSynthesiaKeyboardBed(piano: piano, bars: bars, playheadSec: playheadSec, showLabels: showNoteLabels, width: w, height: keyH)
                            .frame(width: w, height: keyH)
                    }
                }
                .onChange(of: timeline.date) { now in advanceTimeline(now: now, score: curScore, bars: bars, totalSec: totalSec) }
            }
        }
        .statusBarHidden(true)
        .onAppear {
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
            piano.stopAllPlaybackAndNotes()
            seekMeasure(initialMeasure, score: curScore, bars: bars, autoStart: true)
        }
        .onDisappear { stopAndSilence() }
        .onChange(of: usePedal) { on in if !on { pedalVisualDown = false; piano.emitPreviewSustainPedal(false) } }
        .onChange(of: piano.activeHeldNotes) { held in
            guard waitMode, isPlaying else { return }
            for n in held.keys { satisfiedWaitNotes.insert(n) }
        }
    }

    private func togglePlay() {
        if isPlaying { stopAndSilence() }
        else {
            if countInOn && playheadSec <= 0.1 { countInLeft = 4; countInAccumSec = 0 }
            lastTickDate = Date(); isPlaying = true
        }
    }

    private func advanceTimeline(now: Date, score: CompiledPianoScore, bars: [WaterfallNoteBar], totalSec: Double) {
        guard isPlaying else { return }
        let rawDt = min(0.08, max(0.0, now.timeIntervalSince(lastTickDate ?? now)))
        lastTickDate = now
        if countInLeft > 0 {
            let beatSec = 60.0 / (max(30.0, score.baseBpm) * speedScale)
            if countInAccumSec <= 0.0001 { piano.synth.playMetronomeClick(strong: countInLeft == 4) }
            countInAccumSec += rawDt
            if countInAccumSec >= beatSec {
                countInAccumSec -= beatSec; countInLeft -= 1
                if countInLeft > 0 { piano.synth.playMetronomeClick(strong: false) }
            }
            return
        }
        let targetSec = playheadSec + rawDt * speedScale
        if let la = loopA, let lb = loopB, lb >= la, let endM = score.measures.first(where: { $0.measureNumber == lb }), targetSec >= endM.endSec {
            seekMeasure(la, score: score, bars: bars, autoStart: true); return
        }
        if waitMode {
            let blocking = bars.filter { !triggeredIds.contains($0.id) && $0.startSec <= targetSec }
            let req = Set(blocking.map(\.note))
            if !req.isEmpty && !satisfiedWaitNotes.isSuperset(of: req) { playheadSec = blocking.map(\.startSec).min() ?? playheadSec; return }
            for b in blocking { triggeredIds.insert(b.id) }
            satisfiedWaitNotes.subtract(req); playheadSec = targetSec
        } else {
            playheadSec = targetSec
            while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec <= playheadSec {
                let d = score.pedals[nextPedalIdx].down; pedalVisualDown = usePedal && d
                if usePedal && !muteGuideAudio { piano.emitPreviewSustainPedal(d) }
                nextPedalIdx += 1
            }
            for b in bars where !triggeredIds.contains(b.id) && b.startSec <= playheadSec {
                triggeredIds.insert(b.id)
                if !muteGuideAudio {
                    let mix = b.isRightHand ? handFilter.rhScale : handFilter.lhScale
                    let vel = UInt8(min(127, max(18, Int((Double(b.velocity) * mix).rounded()))))
                    activeAutoNoteEnds[b.note] = max(activeAutoNoteEnds[b.note] ?? 0, b.startSec + b.durationSec)
                    piano.emitPreviewSoundOn(note: b.note, velocity: vel)
                }
            }
            for (n, endT) in activeAutoNoteEnds where endT <= playheadSec {
                activeAutoNoteEnds.removeValue(forKey: n)
                if piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
            }
        }
        if let m = score.measures.first(where: { playheadSec >= $0.startSec && playheadSec < $0.endSec }) {
            currentMeasure = m.measureNumber
            if metronomeOn && m.endSec > m.startSec {
                let beat = m.startBeat + min(1, max(0, (playheadSec - m.startSec) / (m.endSec - m.startSec))) * (m.endBeat - m.startBeat)
                let bi = Int(floor(beat + 0.001))
                if bi > lastClickBeat { lastClickBeat = bi; piano.synth.playMetronomeClick(strong: Int(floor(beat - m.startBeat + 0.001)) == 0) }
            }
        }
        if playheadSec >= totalSec { seekMeasure(score.measures.first?.measureNumber ?? 1, score: score, bars: bars, autoStart: false) }
    }

    private func seekFraction(_ frac: Double, score: CompiledPianoScore, bars: [WaterfallNoteBar]) {
        let targetSec = min(1, max(0, frac)) * max(0.5, score.totalSec)
        let m = score.measures.first(where: { targetSec >= $0.startSec && targetSec < $0.endSec }) ?? score.measures.last
        silenceAutoNotesOnly(); triggeredIds.removeAll(); satisfiedWaitNotes.removeAll()
        currentMeasure = m?.measureNumber ?? 1; playheadSec = targetSec; lastClickBeat = -1; countInLeft = 0
        for b in bars where b.startSec < targetSec - 0.005 { triggeredIds.insert(b.id) }
        nextPedalIdx = 0; while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec <= targetSec { pedalVisualDown = usePedal && score.pedals[nextPedalIdx].down; nextPedalIdx += 1 }
        lastTickDate = Date()
    }

    private func seekMeasure(_ targetM: Int, score: CompiledPianoScore, bars: [WaterfallNoteBar], autoStart: Bool) {
        silenceAutoNotesOnly(); triggeredIds.removeAll(); satisfiedWaitNotes.removeAll()
        let m = score.measures.first(where: { $0.measureNumber == targetM }) ?? (targetM <= 1 ? score.measures.first : score.measures.last)
        currentMeasure = m?.measureNumber ?? 1
        let startS = m?.startSec ?? 0; playheadSec = startS - 0.9; lastClickBeat = -1
        countInLeft = (autoStart && countInOn) ? 4 : 0; countInAccumSec = 0
        for b in bars where b.startSec < startS - 0.005 { triggeredIds.insert(b.id) }
        nextPedalIdx = 0; while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec < startS - 0.005 { nextPedalIdx += 1 }
        lastTickDate = Date(); isPlaying = autoStart
    }

    private func silenceAutoNotesOnly() {
        for n in activeAutoNoteEnds.keys where piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
        activeAutoNoteEnds.removeAll(); pedalVisualDown = false; piano.emitPreviewSustainPedal(false)
    }

    private func stopAndSilence() { isPlaying = false; countInLeft = 0; silenceAutoNotesOnly(); piano.stopAllPlaybackAndNotes() }
}
