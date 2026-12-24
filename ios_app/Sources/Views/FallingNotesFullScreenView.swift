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
    @State private var handFilter: FallingHandFilter = .both
    @State private var speedScale: Double = 1.0
    @State private var playheadSec: Double = -0.9
    @State private var lastTickDate: Date? = nil
    @State private var triggeredIds: Set<Int> = []
    @State private var activeAutoNotes: Set<UInt8> = []
    @State private var satisfiedWaitNotes: Set<UInt8> = []
    @State private var nextPedalIdx: Int = 0
    @State private var currentMeasure: Int = 1

    private let lookaheadSec: Double = 3.6
    private let keyBounds: ClosedRange<UInt8> = 21...108

    var body: some View {
        let bars = WaterfallTimelineGeometry.buildBars(score: score, handFilter: handFilter)
        let totalSec = score.totalSec + 1.4

        ZStack {
            LinearGradient(
                colors: [AppllamaTokens.Primitive.obsidian950, AppllamaTokens.Primitive.obsidian900, AppllamaTokens.Primitive.obsidian950],
                startPoint: .top, endPoint: .bottom
            ).ignoresSafeArea()

            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                GeometryReader { geo in
                    let w = max(320, geo.size.width)
                    let h = max(300, geo.size.height)
                    let isPortrait = h > w || w < 760
                    let topBarH: CGFloat = isPortrait ? 92 : 56
                    let keyH: CGFloat = min(150, max(108, h * 0.21))
                    let fallH = max(120, h - topBarH - keyH)

                    VStack(spacing: 0) {
                        topControlStrip(bars: bars, isPortrait: isPortrait)
                            .frame(height: topBarH)
                            .padding(.horizontal, 10)
                        waterfallCanvas(bars: bars).frame(width: w, height: fallH)
                        WaterfallSynthesiaKeyboardBed(piano: piano, bars: bars, playheadSec: playheadSec, width: w, height: keyH)
                            .frame(width: w, height: keyH)
                    }
                }
                .onChange(of: timeline.date) { now in advanceTimeline(now: now, bars: bars, totalSec: totalSec) }
            }
        }
        .onAppear {
            guard keyBounds.count == 88 else { return }
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
            piano.stopAllPlaybackAndNotes()
            seekMeasure(initialMeasure, bars: bars, autoStart: true)
        }
        .onDisappear { stopAndSilence() }
        .onChange(of: piano.activeHeldNotes) { held in
            guard waitMode, isPlaying else { return }
            for n in held.keys { satisfiedWaitNotes.insert(n) }
        }
    }

    @ViewBuilder
    private func topControlStrip(bars: [WaterfallNoteBar], isPortrait: Bool) -> some View {
        let exitBtn = Button { stopAndSilence(); dismiss() } label: {
            Label("Thoát", systemImage: "arrow.down.right.and.arrow.up.left").font(.caption.weight(.semibold))
        }.buttonStyle(.bordered).tint(AppllamaTokens.Primitive.goldBrand)

        let titleBlock = VStack(alignment: .leading, spacing: 1) {
            Text(score.title).font(.caption.weight(.bold)).foregroundStyle(.white).lineLimit(1)
            Text(muteGuideAudio ? "Nhạc mẫu: TẮT • Chỉ phát tiếng đàn do bạn đánh"
                 : (waitMode ? "Đợi phím: bấm đúng phím sáng để rơi tiếp" : "Ô \(currentMeasure)/\(score.totalMeasures) • Vàng: Phải • Bạc: Trái"))
                .font(.caption2).foregroundStyle(AppllamaTokens.Primitive.goldBrand).appllamaTabular().lineLimit(1)
        }

        let playBtn = Button {
            if isPlaying { stopAndSilence() } else { lastTickDate = Date(); isPlaying = true }
        } label: {
            Label(isPlaying ? "Dừng" : "Chạy", systemImage: isPlaying ? "pause.fill" : "play.fill").font(.caption.weight(.bold))
        }.buttonStyle(.borderedProminent).tint(AppllamaTokens.Primitive.goldBrand).foregroundStyle(AppllamaTokens.Primitive.obsidian950)

        let extraControls = HStack(spacing: 6) {
            Button { muteGuideAudio.toggle(); if muteGuideAudio { silenceAutoNotesOnly() } } label: {
                Label(muteGuideAudio ? "Nhạc mẫu: TẮT (Chỉ đàn tay)" : "Nhạc mẫu: BẬT",
                      systemImage: muteGuideAudio ? "speaker.slash.fill" : "speaker.wave.2.fill").font(.caption2.weight(.bold))
            }
            .buttonStyle(.borderedProminent)
            .tint(muteGuideAudio ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.obsidian800)
            .foregroundStyle(muteGuideAudio ? AppllamaTokens.Primitive.obsidian950 : .white)

            Button { seekMeasure(currentMeasure - 1, bars: bars, autoStart: isPlaying) } label: { Image(systemName: "backward.frame.fill") }
                .buttonStyle(.bordered).tint(.white)
            Button { seekMeasure(currentMeasure + 1, bars: bars, autoStart: isPlaying) } label: { Image(systemName: "forward.frame.fill") }
                .buttonStyle(.bordered).tint(.white)
            Picker("Tay", selection: $handFilter) { ForEach(FallingHandFilter.allCases) { f in Text(f.rawValue).tag(f) } }
                .pickerStyle(.menu).tint(AppllamaTokens.Primitive.goldBrand)
            Menu {
                ForEach([0.5, 0.75, 1.0, 1.25], id: \.self) { s in Button("\(Int(s * 100))% (\(Int(score.baseBpm * s)) BPM)") { speedScale = s } }
            } label: {
                Text("\(Int(speedScale * 100))%").font(.caption.weight(.bold)).appllamaTabular()
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(AppllamaTokens.Primitive.obsidian800).foregroundStyle(.white).clipShape(Capsule(style: .continuous))
            }
            Toggle("Pedal", isOn: $usePedal).toggleStyle(.button).font(.caption2.weight(.semibold)).tint(AppllamaTokens.Primitive.goldBrand)
                .onChange(of: usePedal) { on in if !on { piano.emitPreviewSustainPedal(false) } }
            Toggle("Đợi", isOn: $waitMode).toggleStyle(.button).font(.caption2.weight(.semibold)).tint(AppllamaTokens.Primitive.goldBrand)
        }

        if isPortrait {
            VStack(spacing: 4) {
                HStack(spacing: 8) { exitBtn; titleBlock; Spacer(minLength: 4); playBtn }
                ScrollView(.horizontal, showsIndicators: false) { extraControls }
            }
        } else {
            HStack(spacing: 8) {
                exitBtn; titleBlock; Spacer(minLength: 4)
                ScrollView(.horizontal, showsIndicators: false) { extraControls }
                playBtn
            }
        }
    }

    private func waterfallCanvas(bars: [WaterfallNoteBar]) -> some View {
        Canvas { ctx, size in
            let pxPerSec = size.height / CGFloat(lookaheadSec)
            for bar in bars {
                let dtStart = bar.startSec - playheadSec
                let dtEnd = (bar.startSec + bar.durationSec) - playheadSec
                if dtEnd < -0.05 || dtStart > lookaheadSec { continue }
                let bottomY = min(size.height, size.height - CGFloat(max(0, dtStart)) * pxPerSec)
                let topY = max(0, size.height - CGFloat(dtEnd) * pxPerSec)
                let barH = max(14, bottomY - topY)
                let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: bar.note, width: size.width)
                let rect = CGRect(x: nx, y: bottomY - barH, width: nw, height: barH)
                let fill = bar.isRightHand ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.stone100
                ctx.fill(Path(roundedRect: rect, cornerRadius: min(7, nw * 0.45)), with: .color(fill.opacity(0.92)))
                if nw >= 8 {
                    let label = Text(PitchHelper.latin(bar.note).filter { !$0.isNumber })
                        .font(.system(size: min(11, max(7.5, nw * 0.52)), weight: .bold))
                        .foregroundColor(AppllamaTokens.Primitive.obsidian950)
                    ctx.draw(label, at: CGPoint(x: rect.midX, y: max(rect.minY + 8, rect.maxY - 9)))
                }
            }
            ctx.fill(Path(CGRect(x: 0, y: size.height - 3, width: size.width, height: 3)),
                     with: .color(AppllamaTokens.Primitive.goldBrand.opacity(0.72)))
        }
    }

    private func advanceTimeline(now: Date, bars: [WaterfallNoteBar], totalSec: Double) {
        guard isPlaying else { return }
        let dt = min(0.08, max(0.0, now.timeIntervalSince(lastTickDate ?? now))) * speedScale
        lastTickDate = now
        let targetSec = playheadSec + dt

        if waitMode {
            let blocking = bars.filter { !triggeredIds.contains($0.id) && $0.startSec <= targetSec }
            let required = Set(blocking.map(\.note))
            if !required.isEmpty && !satisfiedWaitNotes.isSuperset(of: required) {
                playheadSec = blocking.map(\.startSec).min() ?? playheadSec
                return
            }
            for b in blocking { triggeredIds.insert(b.id) }
            satisfiedWaitNotes.subtract(required)
            playheadSec = targetSec
        } else {
            playheadSec = targetSec
            while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec <= playheadSec {
                if usePedal && !muteGuideAudio { piano.emitPreviewSustainPedal(score.pedals[nextPedalIdx].down) }
                nextPedalIdx += 1
            }
            for b in bars where !triggeredIds.contains(b.id) && b.startSec <= playheadSec {
                triggeredIds.insert(b.id)
                if !muteGuideAudio { activeAutoNotes.insert(b.note); piano.emitPreviewSoundOn(note: b.note, velocity: b.velocity) }
            }
            for n in Array(activeAutoNotes) {
                let held = bars.contains { $0.note == n && playheadSec >= $0.startSec && playheadSec <= ($0.startSec + $0.durationSec) }
                if !held {
                    activeAutoNotes.remove(n)
                    if piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
                }
            }
        }
        if let m = score.measures.first(where: { playheadSec >= $0.startSec && playheadSec < $0.endSec }) { currentMeasure = m.measureNumber }
        if playheadSec >= totalSec { seekMeasure(1, bars: bars, autoStart: false) }
    }

    private func seekMeasure(_ targetM: Int, bars: [WaterfallNoteBar], autoStart: Bool) {
        silenceAutoNotesOnly()
        triggeredIds.removeAll(); satisfiedWaitNotes.removeAll()
        let m = score.measures.first(where: { $0.measureNumber == targetM }) ?? (targetM <= 1 ? score.measures.first : score.measures.last)
        currentMeasure = m?.measureNumber ?? 1
        let startS = m?.startSec ?? 0
        playheadSec = startS - 0.9
        for b in bars where b.startSec < startS - 0.005 { triggeredIds.insert(b.id) }
        nextPedalIdx = 0
        while nextPedalIdx < score.pedals.count && score.pedals[nextPedalIdx].sec < startS - 0.005 { nextPedalIdx += 1 }
        lastTickDate = Date(); isPlaying = autoStart
    }

    private func silenceAutoNotesOnly() {
        for n in activeAutoNotes where piano.activeHeldNotes[n] == nil { piano.emitPreviewSoundOff(note: n) }
        activeAutoNotes.removeAll()
        piano.emitPreviewSustainPedal(false)
    }

    private func stopAndSilence() {
        isPlaying = false; silenceAutoNotesOnly(); piano.stopAllPlaybackAndNotes()
    }
}
