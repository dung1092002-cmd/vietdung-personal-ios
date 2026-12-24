import SwiftUI

/// Physical 2-octave touch keyboard (C4–C6, 15 white + 10 overlapping black keys) matching PC design.
struct PianoTwoOctaveView: View {
    @ObservedObject var piano: PianoPracticeEngine
    var height: CGFloat = 148

    private let notes: [UInt8] = Array(60...84)

    var body: some View {
        let whites = notes.filter { !PitchHelper.isBlackKey($0) }
        let blacks = notes.filter { PitchHelper.isBlackKey($0) }
        let whiteIndex = Dictionary(uniqueKeysWithValues: whites.enumerated().map { ($0.element, $0.offset) })
        let targets = piano.guidedWaitMode ? piano.currentGuidedTargetNotes : []

        GeometryReader { geo in
            let w = max(200, geo.size.width)
            let whiteW = w / CGFloat(max(1, whites.count))
            let blackW = max(14, whiteW * 0.62)
            let blackH = height * 0.59

            ZStack(alignment: .topLeading) {
                HStack(spacing: 1) {
                    ForEach(whites, id: \.self) { note in
                        let pressed = piano.activeHeldNotes[note] != nil
                        let targeted = targets.contains(note)
                        let fill: Color = pressed ? AppllamaTokens.Primitive.goldBrand
                            : (targeted ? AppllamaTokens.Primitive.goldBrand.opacity(0.32) : Color.white)
                        VStack {
                            Spacer()
                            Text(PitchHelper.solfege(note))
                                .font(.system(size: max(8, min(11, whiteW * 0.25)), weight: .semibold))
                                .foregroundStyle(AppllamaTokens.Primitive.navyBrand)
                                .lineLimit(1).minimumScaleFactor(0.6)
                                .padding(.bottom, 8)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(fill)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(AppllamaTokens.Semantic.hairline, lineWidth: 1))
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                            .onEnded { _ in piano.virtualNoteUp(note: note) })
                    }
                }
                ForEach(blacks, id: \.self) { note in
                    if let leftIdx = whiteIndex[note - 1] {
                        let pressed = piano.activeHeldNotes[note] != nil
                        let targeted = targets.contains(note)
                        let fill: Color = pressed ? AppllamaTokens.Primitive.goldBrand
                            : (targeted ? AppllamaTokens.Primitive.navyBrand : AppllamaTokens.Primitive.obsidian950)
                        VStack {
                            Spacer()
                            Text(PitchHelper.solfege(note))
                                .font(.system(size: max(6.5, min(9.5, blackW * 0.28)), weight: .semibold))
                                .foregroundStyle(pressed ? AppllamaTokens.Primitive.obsidian950 : Color.white)
                                .lineLimit(1).minimumScaleFactor(0.55)
                                .padding(.bottom, 6)
                        }
                        .frame(width: blackW, height: blackH)
                        .background(LinearGradient(colors: [AppllamaTokens.Primitive.obsidian800, fill], startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .offset(x: CGFloat(leftIdx + 1) * whiteW - blackW * 0.5, y: 0)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in if piano.activeHeldNotes[note] == nil { piano.virtualNoteDown(note: note) } }
                            .onEnded { _ in piano.virtualNoteUp(note: note) })
                    }
                }
            }
        }
        .frame(height: height)
        .padding(4)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
