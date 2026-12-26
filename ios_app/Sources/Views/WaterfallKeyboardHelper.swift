import SwiftUI

enum FallingHandFilter: String, CaseIterable, Identifiable {
    case both = "2 tay (100%)"
    case lhFocus = "Phải 35% + Trái 100%"
    case rhFocus = "Trái 35% + Phải 100%"
    case rightOnly = "Chỉ Tay phải"
    case leftOnly = "Chỉ Tay trái"
    var id: String { rawValue }
    var rhScale: Double {
        switch self {
        case .leftOnly: return 0
        case .lhFocus: return 0.35
        default: return 1.0
        }
    }
    var lhScale: Double {
        switch self {
        case .rightOnly: return 0
        case .rhFocus: return 0.35
        default: return 1.0
        }
    }
}

struct FallingNotesLaunchTarget: Identifiable {
    let id = UUID()
    let score: CompiledPianoScore
    let startMeasure: Int
}

struct WaterfallNoteBar: Identifiable {
    let id: Int
    let note: UInt8
    let isRightHand: Bool
    let startSec: Double
    let durationSec: Double
    let velocity: UInt8
    let isAccent: Bool
}

enum WaterfallTimelineGeometry {
    static let keyBounds: ClosedRange<UInt8> = 21...108

    static func buildBars(score: CompiledPianoScore, handFilter: FallingHandFilter, transpose: Int = 0) -> [WaterfallNoteBar] {
        var bars: [WaterfallNoteBar] = []
        bars.reserveCapacity(score.events.count)
        for ev in score.events {
            if ev.isRightHand && handFilter.rhScale <= 0.01 { continue }
            if !ev.isRightHand && handFilter.lhScale <= 0.01 { continue }
            let shifted = min(108, max(21, Int(ev.midiNote) + transpose))
            bars.append(WaterfallNoteBar(
                id: ev.id, note: UInt8(shifted), isRightHand: ev.isRightHand,
                startSec: ev.startSec, durationSec: max(0.08, ev.durationSec),
                velocity: ev.velocity, isAccent: ev.isAccent
            ))
        }
        return bars
    }

    static func keyMetrics(width: CGFloat) -> (whiteNotes: [UInt8], whiteIndex: [UInt8: Int], whiteW: CGFloat, blackW: CGFloat) {
        let whites = keyBounds.filter { !PitchHelper.isBlackKey($0) }
        let whiteW = width / CGFloat(max(1, whites.count))
        let map = Dictionary(uniqueKeysWithValues: whites.enumerated().map { ($0.element, $0.offset) })
        return (whites, map, whiteW, max(5.5, whiteW * 0.62))
    }

    static func noteFrameX(note: UInt8, width: CGFloat) -> (x: CGFloat, w: CGFloat) {
        let g = keyMetrics(width: width)
        if !PitchHelper.isBlackKey(note), let idx = g.whiteIndex[note] {
            return (CGFloat(idx) * g.whiteW + 0.6, max(4.0, g.whiteW - 1.2))
        }
        if let leftIdx = g.whiteIndex[note - 1] {
            return (CGFloat(leftIdx + 1) * g.whiteW - g.blackW * 0.5, g.blackW)
        }
        return (0, g.whiteW)
    }
}

/// 3D-shaded 88-key grand piano keyboard bed with crimson felt strip & sky-blue/gold/emerald highlights.
struct WaterfallSynthesiaKeyboardBed: View {
    @ObservedObject var piano: PianoPracticeEngine
    let bars: [WaterfallNoteBar]
    let playheadSec: Double
    let showLabels: Bool
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let g = WaterfallTimelineGeometry.keyMetrics(width: width)
        let activeRight = Set(bars.filter { $0.isRightHand && playheadSec >= $0.startSec && playheadSec <= $0.startSec + $0.durationSec }.map(\.note))
        let activeLeft = Set(bars.filter { !$0.isRightHand && playheadSec >= $0.startSec && playheadSec <= $0.startSec + $0.durationSec }.map(\.note))

        ZStack(alignment: .topLeading) {
            HStack(spacing: 0.7) {
                ForEach(g.whiteNotes, id: \.self) { note in
                    let userHeld = piano.activeHeldNotes[note] != nil
                    let rhHit = activeRight.contains(note)
                    let lhHit = activeLeft.contains(note)
                    let fill: Color = userHeld ? AppllamaTokens.Semantic.positive
                        : (rhHit ? AppllamaTokens.Primitive.goldBrand : (lhHit ? AppllamaTokens.StudioAqua : Color.white))
                    VStack {
                        Spacer()
                        if showLabels && (Int(note) % 12 == 0 || g.whiteW >= 15) {
                            Text(Int(note) % 12 == 0 ? PitchHelper.latin(note) : String(PitchHelper.latin(note).filter { !$0.isNumber }))
                                .font(.system(size: max(6.5, min(9.5, g.whiteW * 0.42)), weight: .semibold))
                                .foregroundStyle(AppllamaTokens.Primitive.obsidian950.opacity(0.84))
                                .padding(.bottom, 4)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(LinearGradient(colors: [fill.opacity(0.88), fill], startPoint: .top, endPoint: .bottom))
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                        .onEnded { _ in piano.virtualNoteUp(note: note) })
                }
            }
            Rectangle().fill(AppllamaTokens.Primitive.feltCrimson).frame(width: width, height: 3.5)
            ForEach(WaterfallTimelineGeometry.keyBounds.filter { PitchHelper.isBlackKey($0) }, id: \.self) { note in
                let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: note, width: width)
                let userHeld = piano.activeHeldNotes[note] != nil
                let rhHit = activeRight.contains(note)
                let lhHit = activeLeft.contains(note)
                let topCol: Color = userHeld ? AppllamaTokens.Semantic.positive
                    : (rhHit ? AppllamaTokens.Primitive.goldBrand : (lhHit ? AppllamaTokens.StudioAqua : AppllamaTokens.Primitive.obsidian800))
                let botCol: Color = userHeld ? AppllamaTokens.Semantic.positive
                    : (rhHit ? AppllamaTokens.Primitive.goldBrand : (lhHit ? AppllamaTokens.StudioIce : AppllamaTokens.Primitive.obsidian950))
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(LinearGradient(colors: [topCol, botCol], startPoint: .top, endPoint: .bottom))
                    .frame(width: nw, height: height * 0.60)
                    .offset(x: nx, y: 2)
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                        .onEnded { _ in piano.virtualNoteUp(note: note) })
            }
        }
    }
}

extension AppllamaTokens {
    static var StudioAqua: Color { Primitive.studioAqua }
    static var StudioIce: Color { Primitive.studioIce }
}
