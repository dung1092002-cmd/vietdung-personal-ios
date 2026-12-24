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
    @State private var activeAutoNotes: Set<UInt8> = []
    @State private var satisfiedWaitNotes: Set<UInt8> = []
    @State private var nextPedalIdx: Int = 0
    @State private var currentMeasure: Int = 1
    @State private var pedalVisualDown: Bool = false

    private let lookaheadSec: Double = 3.6
    private let keyBounds: ClosedRange<UInt8> = 21...108

    var body: some View {
        let bars = WaterfallTimelineGeometry.buildBars(score: score, handFilter: handFilter, transpose: transpose)
        let totalSec = max(1.0, score.totalSec + 1.4)

        ZStack {
            AppllamaTokens.Primitive.studioRow2.ignoresSafeArea()
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                GeometryReader { geo in
                    let w = max(320, geo.size.width)
                    let h = max(300, geo.size.height)
                    let isPortrait = h > w || w < 780
                    let topBarH: CGFloat = isPortrait ? 112 : 84
                    let keyH: CGFloat = min(148, max(106, h * 0.21))
                    let fallH = max(120, h - topBarH - keyH)

                    VStack(spacing: 0) {
                        FallingNotesHeaderBar(
                            title: score.title, baseBpm: score.baseBpm, totalMeasures: score.totalMeasures,
                            currentMeasure: currentMeasure, isPortrait: isPortrait, isPlaying: isPlaying,
                            muteGuideAudio: $muteGuideAudio, handFilter: $handFilter, speedScale: $speedScale,
                            transpose: $transpose, loopA: $loopA, loopB: $loopB,
                            usePedal: $usePedal, waitMode: $waitMode, showNoteLabels: $showNoteLabels,
                            onExit: { stopAndSilence(); dismiss() },
                            onTogglePlay: { if isPlaying { stopAndSilence() } else { lastTickDate = Date(); isPlaying = true } },
                            onStepMeasure: { d in seekMeasure(currentMeasure + d, bars: bars, autoStart: isPlaying) },
                            onLoopB: { if loopA == nil { loopA = 1 }; loopB = max(loopA ?? 1, currentMeasure); seekMeasure(loopA ?? 1, bars: bars, autoStart: true) },
                            onMuteToggle: { if muteGuideAudio { silenceAutoNotesOnly() } }
                        ).frame(height: topBarH)

                        waterfallStage(bars: bars, fallH: fallH).frame(width: w, height: fallH)
                        WaterfallSynthesiaKeyboardBed(piano: piano, bars: bars, playheadSec: playheadSec, showLabels: showNoteLabels, width: w, height: keyH)
                            .frame(width: w, height: keyH)
                    }
                }
                .onChange(of: timeline.date) { now in advanceTimeline(now: now, bars: bars, totalSec: totalSec) }
            }
        }
        .statusBarHidden(true)
        .onAppear {
            guard keyBounds.count == 88 else { return }
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
            piano.stopAllPlaybackAndNotes()
            seekMeasure(initialMeasure, bars: bars, autoStart: true)
        }
        .onDisappear { stopAndSilence() }
        .onChange(of: usePedal) { on in if !on { pedalVisualDown = false; piano.emitPreviewSustainPedal(false) } }
        .onChange(of: piano.activeHeldNotes) { held in
            guard waitMode, isPlaying else { return }
            for n in held.keys { satisfiedWaitNotes.insert(n) }
        }
    }

    private func waterfallStage(bars: [WaterfallNoteBar], fallH: CGFloat) -> some View {
        let chordHud = IOSChordHarmonyAnalyzer.hudAt(score: score, sec: max(0, playheadSec), transpose: transpose)
        return ZStack {
            Canvas { ctx, size in
                let pxPerSec = size.height / CGFloat(lookaheadSec)
                let g = WaterfallTimelineGeometry.keyMetrics(width: size.width)
                for cOct: UInt8 in [24, 36, 48, 60, 72, 84, 96] {
                    if let idx = g.whiteIndex[cOct] {
                        let x = CGFloat(idx) * g.whiteW
                        var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        ctx.stroke(p, with: .color(AppllamaTokens.Primitive.studioBorder.opacity(0.32)), lineWidth: 1)
                    }
                }
                for bar in bars {
                    let dtStart = bar.startSec - playheadSec
                    let dtEnd = (bar.startSec + bar.durationSec) - playheadSec
                    if dtEnd < -0.05 || dtStart > lookaheadSec { continue }
                    let hitting = playheadSec >= bar.startSec && playheadSec <= bar.startSec + bar.durationSec
                    let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: bar.note, width: size.width)
                    if hitting {
                        let beamCol = bar.isRightHand ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioAqua
                        ctx.fill(Path(CGRect(x: nx - 2, y: size.height * 0.25, width: nw + 4, height: size.height * 0.75)),
                                 with: .color(beamCol.opacity(0.16)))
                    }
                    let bottomY = min(size.height, size.height - CGFloat(max(0, dtStart)) * pxPerSec)
                    let topY = max(0, size.height - CGFloat(dtEnd) * pxPerSec)
                    let barH = max(14, bottomY - topY)
                    let rect = CGRect(x: nx, y: bottomY - barH, width: nw, height: barH)
                    let fill = bar.isRightHand ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioIce
                    ctx.fill(Path(roundedRect: rect.insetBy(dx: -2, dy: -2), cornerRadius: 7), with: .color(fill.opacity(0.24)))
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(6, nw * 0.38)), with: .color(fill.opacity(0.95)))
                    if showNoteLabels && nw >= 8 {
                        let label = Text(PitchHelper.latin(bar.note).filter { !$0.isNumber })
                            .font(.system(size: min(10.5, max(7.5, nw * 0.46)), weight: .bold))
                            .foregroundColor(AppllamaTokens.Primitive.obsidian950)
                        ctx.draw(label, at: CGPoint(x: rect.midX, y: max(rect.minY + 7, rect.maxY - 8)))
                    }
                }
                ctx.fill(Path(CGRect(x: 0, y: size.height - 2, width: size.width, height: 2)),
                         with: .color(AppllamaTokens.Primitive.studioBorder))
            }
            VStack {
                if let ch = chordHud {
                    Text("Hợp âm: \(ch.chordSymbol) (\(ch.roman))  •  \(ch.keyLabel)")
                        .font(.caption.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(AppllamaTokens.Primitive.studioRow1.opacity(0.86))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
                        .padding(.top, 10)
                }
                Spacer()
                if pedalVisualDown {
                    HStack {
                        Label("Pedal: Đang giữ ngân", systemImage: "waveform").font(.caption2.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(AppllamaTokens.Primitive.studioRow1.opacity(0.88))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .padding(.leading, 12).padding(.bottom, 10)
                        Spacer()
                    }
                }
            }.frame(height: fallH)
        }
    }

    private func advanceTimeline(now: Date, bars: [WaterfallNoteBar], totalSec: Double) {
        guard isPlaying else { return }
        let dt = min(0.08, max(0.0, now.timeIntervalSince(lastTickDate ?? now))) * speedScale
        lastTickDate = now
        let targetSec = playheadSec + dt
        if let la = loopA, let lb = loopB, lb >= la, let endM = score.measures.first(where: { $0.measureNumber == lb }), targetSec >= endM.endSec {
            seekMeasure(la, bars: bars, autoStart: true); return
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
                    activeAutoNotes.insert(b.note); piano.emitPreviewSoundOn(note: b.note, velocity: vel)
                }
            }
            for n in Array(activeAutoNotes) where !bars.contains(where: { $0.note == n && playheadSec >= $0.startSec && playheadSec <= ($0.startSec + $0.durationSec) }) {
                activeAutoNotes.remove(n); if piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
            }
        }
        if let m = score.measures.first(where: { playheadSec >= $0.startSec && playheadSec < $0.endSec }) { currentMeasure = m.measureNumber }
        if playheadSec >= totalSec { seekMeasure(1, bars: bars, autoStart: false) }
    }

    private func seekMeasure(_ targetM: Int, bars: [WaterfallNoteBar], autoStart: Bool) {
        silenceAutoNotesOnly(); triggeredIds.removeAll(); satisfiedWaitNotes.removeAll()
        let m = score.measures.first(where: { $0.measureNumber == targetM }) ?? (targetM <= 1 ? score.measures.first : score.measures.last)
        currentMeasure = m?.measureNumber ?? 1
        let startS = m?.startSec ?? 0; playheadSec = startS - 0.9
        for b in bars where b.startSec < startS - 0.005 { triggeredIds.insert(b.id) }
        nextPedalIdx = 0; while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec < startS - 0.005 { nextPedalIdx += 1 }
        lastTickDate = Date(); isPlaying = autoStart
    }

    private func silenceAutoNotesOnly() {
        for n in activeAutoNotes where piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
        activeAutoNotes.removeAll(); pedalVisualDown = false; piano.emitPreviewSustainPedal(false)
    }

    private func stopAndSilence() { isPlaying = false; silenceAutoNotesOnly(); piano.stopAllPlaybackAndNotes() }
}
