import SwiftUI

struct FallingNotesFullScreenView: View {
    @ObservedObject var piano: PianoPracticeEngine
    let exercise: PianoExerciseSpec
    @Environment(\.dismiss) private var dismiss

    @State private var isPlaying: Bool = false
    @State private var waitMode: Bool = false
    @State private var handFilter: FallingHandFilter = .both
    @State private var speedScale: Double = 1.0
    @State private var playheadSec: Double = -0.9
    @State private var lastTickDate: Date? = nil
    @State private var triggeredIds: Set<Int> = []
    @State private var activeAutoNotes: Set<UInt8> = []
    @State private var satisfiedWaitNotes: Set<UInt8> = []

    private let lookaheadSec: Double = 3.6
    private let keyBounds: ClosedRange<UInt8> = 21...108

    var body: some View {
        let bars = WaterfallTimelineGeometry.buildBars(exercise: exercise, handFilter: handFilter, speedScale: speedScale)
        let totalSec = (bars.map { $0.startSec + $0.durationSec }.max() ?? 1.0) + 1.2

        ZStack {
            LinearGradient(
                colors: [AppllamaTokens.Primitive.obsidian950, AppllamaTokens.Primitive.obsidian900, AppllamaTokens.Primitive.obsidian950],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { timeline in
                GeometryReader { geo in
                    let w = max(320, geo.size.width)
                    let h = max(300, geo.size.height)
                    let topBarH: CGFloat = 58
                    let keyH: CGFloat = min(150, max(108, h * 0.21))
                    let fallH = max(120, h - topBarH - keyH)

                    VStack(spacing: 0) {
                        topControlStrip
                            .frame(height: topBarH)
                            .padding(.horizontal, 14)

                        waterfallCanvas(bars: bars, height: fallH)
                            .frame(width: w, height: fallH)

                        WaterfallSynthesiaKeyboardBed(piano: piano, bars: bars, playheadSec: playheadSec, width: w, height: keyH)
                            .frame(width: w, height: keyH)
                    }
                }
                .onChange(of: timeline.date) { now in
                    advanceTimeline(now: now, bars: bars, totalSec: totalSec)
                }
            }
        }
        .onAppear {
            guard keyBounds.count == 88 else { return }
            piano.stopAllPlaybackAndNotes()
            restartFromTop(autoStart: true)
        }
        .onDisappear { stopAndSilence() }
        .onChange(of: piano.activeHeldNotes) { held in
            guard waitMode, isPlaying else { return }
            for n in held.keys { satisfiedWaitNotes.insert(n) }
        }
    }

    private var topControlStrip: some View {
        HStack(spacing: 10) {
            Button { stopAndSilence(); dismiss() } label: {
                Label("Thoát", systemImage: "arrow.down.right.and.arrow.up.left").font(.caption.weight(.semibold))
            }
            .buttonStyle(.bordered).tint(AppllamaTokens.Primitive.goldBrand)

            VStack(alignment: .leading, spacing: 1) {
                Text(exercise.title).font(.subheadline.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                Text(waitMode ? "Đợi phím: Bấm đúng phím sáng ở vạch đàn để rơi tiếp" : "Thác nốt mẫu • Vàng: Tay phải • Bạc: Tay trái")
                    .font(.caption2).foregroundStyle(AppllamaTokens.Primitive.goldBrand)
            }
            Spacer(minLength: 6)

            Picker("Tay", selection: $handFilter) {
                ForEach(FallingHandFilter.allCases) { f in Text(f.rawValue).tag(f) }
            }
            .pickerStyle(.menu).tint(AppllamaTokens.Primitive.goldBrand)

            Menu {
                ForEach([0.5, 0.75, 1.0, 1.25], id: \.self) { s in
                    Button("\(Int(s * 100))% (\(Int(Double(exercise.defaultBpm) * s)) BPM)") {
                        speedScale = s; restartFromTop(autoStart: isPlaying)
                    }
                }
            } label: {
                Text("\(Int(speedScale * 100))%").font(.caption.weight(.bold)).appllamaTabular()
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(AppllamaTokens.Primitive.obsidian800).foregroundStyle(.white)
                    .clipShape(Capsule(style: .continuous))
            }

            Toggle("Đợi phím", isOn: $waitMode)
                .toggleStyle(.button).font(.caption.weight(.semibold))
                .tint(AppllamaTokens.Primitive.goldBrand)

            Button { restartFromTop(autoStart: true) } label: { Image(systemName: "backward.end.fill") }
                .buttonStyle(.bordered).tint(.white)

            Button {
                if isPlaying { stopAndSilence() } else { lastTickDate = Date(); isPlaying = true }
            } label: {
                Label(isPlaying ? "Tạm dừng" : "Chạy thác nốt", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.borderedProminent)
            .tint(AppllamaTokens.Primitive.goldBrand)
            .foregroundStyle(AppllamaTokens.Primitive.obsidian950)
        }
    }

    private func waterfallCanvas(bars: [WaterfallNoteBar], height: CGFloat) -> some View {
        Canvas { ctx, size in
            for i in 1...3 {
                var wave = Path()
                let baseY = size.height * CGFloat(i) * 0.26
                wave.move(to: CGPoint(x: 0, y: baseY))
                wave.addCurve(to: CGPoint(x: size.width, y: baseY - 14),
                              control1: CGPoint(x: size.width * 0.33, y: baseY - 28),
                              control2: CGPoint(x: size.width * 0.66, y: baseY + 24))
                ctx.stroke(wave, with: .color(AppllamaTokens.Primitive.goldBrand.opacity(0.11)), lineWidth: 1)
            }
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
                let label = Text(PitchHelper.latin(bar.note).filter { !$0.isNumber })
                    .font(.system(size: min(11, max(7.5, nw * 0.52)), weight: .bold))
                    .foregroundColor(AppllamaTokens.Primitive.obsidian950)
                ctx.draw(label, at: CGPoint(x: rect.midX, y: max(rect.minY + 8, rect.maxY - 9)))
            }
            ctx.fill(Path(CGRect(x: 0, y: size.height - 3, width: size.width, height: 3)),
                     with: .color(AppllamaTokens.Primitive.goldBrand.opacity(0.68)))
        }
    }

    private func advanceTimeline(now: Date, bars: [WaterfallNoteBar], totalSec: Double) {
        guard isPlaying else { return }
        let dt = min(0.08, max(0.0, now.timeIntervalSince(lastTickDate ?? now)))
        lastTickDate = now
        let targetSec = playheadSec + dt

        if waitMode {
            let blocking = bars.filter { !triggeredIds.contains($0.id) && $0.startSec <= targetSec }
            let requiredNotes = Set(blocking.map(\.note))
            if !requiredNotes.isEmpty && !satisfiedWaitNotes.isSuperset(of: requiredNotes) {
                playheadSec = blocking.map(\.startSec).min() ?? playheadSec
                return
            }
            if !requiredNotes.isEmpty {
                for b in blocking { triggeredIds.insert(b.id) }
                satisfiedWaitNotes.subtract(requiredNotes)
            }
            playheadSec = targetSec
        } else {
            playheadSec = targetSec
            for b in bars where !triggeredIds.contains(b.id) && b.startSec <= playheadSec {
                triggeredIds.insert(b.id)
                activeAutoNotes.insert(b.note)
                piano.emitPreviewSoundOn(note: b.note, velocity: b.isRightHand ? 92 : 76)
            }
            for n in Array(activeAutoNotes) {
                let stillOn = bars.contains { $0.note == n && playheadSec >= $0.startSec && playheadSec <= ($0.startSec + $0.durationSec) }
                if !stillOn {
                    activeAutoNotes.remove(n)
                    piano.emitPreviewSoundOff(note: n)
                }
            }
        }
        if playheadSec >= totalSec { restartFromTop(autoStart: false) }
    }

    private func restartFromTop(autoStart: Bool) {
        silenceAutoNotes()
        triggeredIds.removeAll()
        satisfiedWaitNotes.removeAll()
        playheadSec = -0.9
        lastTickDate = Date()
        isPlaying = autoStart
    }

    private func stopAndSilence() {
        isPlaying = false
        silenceAutoNotes()
    }

    private func silenceAutoNotes() {
        for n in activeAutoNotes { piano.emitPreviewSoundOff(note: n) }
        activeAutoNotes.removeAll()
        piano.stopAllPlaybackAndNotes()
    }
}
