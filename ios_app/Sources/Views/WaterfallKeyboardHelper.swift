import SwiftUI

enum FallingHandFilter: String, CaseIterable, Identifiable {
    case both = "Ghép 2 tay"
    case rightOnly = "Tay phải (Vàng)"
    case leftOnly = "Tay trái (Bạc)"
    var id: String { rawValue }
}

struct WaterfallNoteBar: Identifiable {
    let id: Int
    let note: UInt8
    let isRightHand: Bool
    let startSec: Double
    let durationSec: Double
}

enum WaterfallTimelineGeometry {
    static let keyBounds: ClosedRange<UInt8> = 21...108

    static func buildBars(exercise: PianoExerciseSpec, handFilter: FallingHandFilter, speedScale: Double) -> [WaterfallNoteBar] {
        let effBpm = max(25.0, Double(exercise.defaultBpm) * speedScale)
        let secPerBeat = 60.0 / effBpm
        var cursor: Double = 0.0
        var bars: [WaterfallNoteBar] = []
        var uid = 0
        for step in exercise.steps {
            let dur = max(0.18, step.beats * secPerBeat * 0.88)
            if handFilter != .leftOnly {
                for n in step.rightHand where keyBounds.contains(n) {
                    uid += 1
                    bars.append(WaterfallNoteBar(id: uid, note: n, isRightHand: true, startSec: cursor, durationSec: dur))
                }
            }
            if handFilter != .rightOnly {
                for n in step.leftHand where keyBounds.contains(n) {
                    uid += 1
                    bars.append(WaterfallNoteBar(id: uid, note: n, isRightHand: false, startSec: cursor, durationSec: dur))
                }
            }
            cursor += max(0.20, step.beats * secPerBeat)
        }
        return bars
    }

    static func keyMetrics(width: CGFloat) -> (whiteNotes: [UInt8], whiteIndex: [UInt8: Int], whiteW: CGFloat, blackW: CGFloat) {
        let whites = keyBounds.filter { !PitchHelper.isBlackKey($0) }
        let whiteW = width / CGFloat(max(1, whites.count))
        let map = Dictionary(uniqueKeysWithValues: whites.enumerated().map { ($0.element, $0.offset) })
        return (whites, map, whiteW, max(6.0, whiteW * 0.64))
    }

    static func noteFrameX(note: UInt8, width: CGFloat) -> (x: CGFloat, w: CGFloat) {
        let g = keyMetrics(width: width)
        if !PitchHelper.isBlackKey(note), let idx = g.whiteIndex[note] {
            return (CGFloat(idx) * g.whiteW + 1.0, max(4.0, g.whiteW - 2.0))
        }
        if let leftIdx = g.whiteIndex[note - 1] {
            let cx = CGFloat(leftIdx + 1) * g.whiteW
            return (cx - g.blackW * 0.5, g.blackW)
        }
        return (0, g.whiteW)
    }
}

struct WaterfallSynthesiaKeyboardBed: View {
    @ObservedObject var piano: PianoPracticeEngine
    let bars: [WaterfallNoteBar]
    let playheadSec: Double
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let g = WaterfallTimelineGeometry.keyMetrics(width: width)
        let activeRight = Set(bars.filter { $0.isRightHand && playheadSec >= $0.startSec && playheadSec <= $0.startSec + $0.durationSec }.map(\.note))
        let activeLeft = Set(bars.filter { !$0.isRightHand && playheadSec >= $0.startSec && playheadSec <= $0.startSec + $0.durationSec }.map(\.note))

        ZStack(alignment: .topLeading) {
            HStack(spacing: 1) {
                ForEach(g.whiteNotes, id: \.self) { note in
                    let userHeld = piano.activeHeldNotes[note] != nil
                    let rhHit = activeRight.contains(note)
                    let lhHit = activeLeft.contains(note)
                    let bg: Color = userHeld ? AppllamaTokens.Semantic.positive
                        : (rhHit ? AppllamaTokens.Primitive.goldBrand : (lhHit ? Color.cyan.opacity(0.88) : AppllamaTokens.Primitive.obsidian800))
                    VStack {
                        Spacer()
                        Text(PitchHelper.latin(note).filter { !$0.isNumber })
                            .font(.system(size: max(7, min(10, g.whiteW * 0.48)), weight: .semibold))
                            .foregroundStyle((rhHit || lhHit || userHeld) ? AppllamaTokens.Primitive.obsidian950 : Color.white.opacity(0.72))
                            .padding(.bottom, 5)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(bg)
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                        .onEnded { _ in piano.virtualNoteUp(note: note) })
                }
            }
            ForEach(WaterfallTimelineGeometry.keyBounds.filter { PitchHelper.isBlackKey($0) }, id: \.self) { note in
                let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: note, width: width)
                let userHeld = piano.activeHeldNotes[note] != nil
                let rhHit = activeRight.contains(note)
                let lhHit = activeLeft.contains(note)
                let bg: Color = userHeld ? AppllamaTokens.Semantic.positive
                    : (rhHit ? AppllamaTokens.Primitive.goldBrand : (lhHit ? Color.cyan : AppllamaTokens.Primitive.obsidian950))
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(bg)
                    .frame(width: nw, height: height * 0.60)
                    .offset(x: nx, y: 0)
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                        .onEnded { _ in piano.virtualNoteUp(note: note) })
            }
        }
    }
}
