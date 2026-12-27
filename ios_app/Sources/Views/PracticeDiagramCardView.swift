import SwiftUI

/// Interactive 2-octave 2-3 black-key map (zero misplaced 'Giữ' badge) + vector keyboard & Grand Staff diagrams.
struct PracticeBlackGroupsDiagramView: View {
    @ObservedObject var piano: PianoPracticeEngine

    private let whites: [UInt8] = [48, 50, 52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71]
    private let blacks: [UInt8] = [49, 51, 54, 56, 58, 61, 63, 66, 68, 70]

    var body: some View {
        let wIdx = Dictionary(uniqueKeysWithValues: whites.enumerated().map { ($0.element, $0.offset) })
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                Text("Cụm 2 phím đen").frame(maxWidth: .infinity).foregroundStyle(PracticeQuietTokens.rhBronze)
                Text("Cụm 3 phím đen").frame(maxWidth: .infinity).foregroundStyle(PracticeQuietTokens.lhBlue)
                Text("Cụm 2 phím đen").frame(maxWidth: .infinity).foregroundStyle(PracticeQuietTokens.rhBronze)
                Text("Cụm 3 phím đen").frame(maxWidth: .infinity).foregroundStyle(PracticeQuietTokens.lhBlue)
            }
            .font(PracticeQuietTokens.font(size: 13, weight: .semibold))
            .frame(maxWidth: 680)

            GeometryReader { geo in
                let w = max(260, geo.size.width)
                let whiteW = w / CGFloat(whites.count)
                let blackW = whiteW * 0.62
                ZStack(alignment: .topLeading) {
                    HStack(spacing: 0) {
                        ForEach(whites, id: \.self) { midi in
                            let pc = Int(midi) % 12
                            let tint = (pc == 0 || pc == 2 || pc == 4) ? PracticeQuietTokens.rhKeyTint : PracticeQuietTokens.lhKeyTint
                            Rectangle()
                                .fill(tint)
                                .overlay(Rectangle().stroke(PracticeQuietTokens.cardBorder, lineWidth: 0.8))
                                .contentShape(Rectangle())
                                .onTapGesture { playShort(midi) }
                        }
                    }
                    ForEach(blacks, id: \.self) { midi in
                        if let li = wIdx[midi - 1] {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(PracticeQuietTokens.navy)
                                .frame(width: blackW, height: 76)
                                .offset(x: CGFloat(li + 1) * whiteW - blackW * 0.5, y: 0)
                                .onTapGesture { playShort(midi) }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(PracticeQuietTokens.mutedInk.opacity(0.45), lineWidth: 1))
            }
            .frame(height: 124)
            .frame(maxWidth: 680)

            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("←  ĐI XUỐNG (Sang trái): ÂM TRẦM HƠN").foregroundStyle(PracticeQuietTokens.lhBlue)
                    Spacer(minLength: 16)
                    Text("ĐI LÊN (Sang phải): ÂM CAO HƠN  →").foregroundStyle(PracticeQuietTokens.rhBronze)
                }
                VStack(spacing: 4) {
                    Text("←  ĐI XUỐNG (Sang trái): ÂM TRẦM HƠN").foregroundStyle(PracticeQuietTokens.lhBlue)
                    Text("ĐI LÊN (Sang phải): ÂM CAO HƠN  →").foregroundStyle(PracticeQuietTokens.rhBronze)
                }
            }
            .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
            .frame(maxWidth: 680)
        }
        .frame(maxWidth: .infinity)
    }

    private func playShort(_ midi: UInt8) {
        piano.emitPreviewSoundOn(note: midi, velocity: 90)
        Task {
            try? await Task.sleep(nanoseconds: 320_000_000)
            piano.emitPreviewSoundOff(note: midi)
        }
    }
}

struct PracticeDiagramCardView: View {
    let spec: IOSAlfredDiagramSpec
    @ObservedObject var piano: PianoPracticeEngine

    var body: some View {
        VStack(spacing: 10) {
            if spec.type == "KeyboardBlackGroups" {
                PracticeBlackGroupsDiagramView(piano: piano)
            } else if spec.type == "GrandStaffOverview" || spec.type == "IntervalComparison" {
                grandStaffCanvas
            } else {
                handPositionKeyboard
            }
            if let cap = spec.captionVi, !cap.isEmpty {
                Text(cap)
                    .font(PracticeQuietTokens.font(size: 13.5))
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
    }

    private var grandStaffCanvas: some View {
        Canvas { ctx, size in
            let w = size.width
            for i in 0..<5 {
                let yT = 24.0 + Double(i) * 11.0
                let yB = 110.0 + Double(i) * 11.0
                var pT = Path(); pT.move(to: CGPoint(x: 20, y: yT)); pT.addLine(to: CGPoint(x: w - 20, y: yT))
                var pB = Path(); pB.move(to: CGPoint(x: 20, y: yB)); pB.addLine(to: CGPoint(x: w - 20, y: yB))
                ctx.stroke(pT, with: .color(PracticeQuietTokens.mutedInk.opacity(0.45)), lineWidth: 1.1)
                ctx.stroke(pB, with: .color(PracticeQuietTokens.mutedInk.opacity(0.45)), lineWidth: 1.1)
            }
            var bar = Path(); bar.move(to: CGPoint(x: 20, y: 24)); bar.addLine(to: CGPoint(x: 20, y: 154))
            ctx.stroke(bar, with: .color(PracticeQuietTokens.headingInk), lineWidth: 2.2)
            ctx.draw(Text("𝄞 Khóa Sol (RH)").font(.system(size: 14, weight: .bold)).foregroundColor(PracticeQuietTokens.rhBronze), at: CGPoint(x: 82, y: 14))
            ctx.draw(Text("𝄢 Khóa Fa (LH)").font(.system(size: 14, weight: .bold)).foregroundColor(PracticeQuietTokens.lhBlue), at: CGPoint(x: 80, y: 100))

            let pts: [(String, Double, Double, Bool)] = [
                ("Đô3", 0.28, 132, false), ("Sol3", 0.42, 115.5, false),
                ("Đô4 (Giữa)", 0.57, 90, true), ("Mi4", 0.72, 68, false), ("Sol4", 0.86, 57, false)
            ]
            for (lbl, fx, y, ledger) in pts {
                let cx = w * fx
                if ledger {
                    var lp = Path(); lp.move(to: CGPoint(x: cx - 14, y: y)); lp.addLine(to: CGPoint(x: cx + 14, y: y))
                    ctx.stroke(lp, with: .color(PracticeQuietTokens.headingInk), lineWidth: 1.5)
                }
                let col = y <= 92 ? PracticeQuietTokens.rhBronze : PracticeQuietTokens.lhBlue
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 7, y: y - 5, width: 14, height: 10)), with: .color(col))
                ctx.draw(Text(lbl).font(.system(size: 11.5, weight: .semibold)).foregroundColor(PracticeQuietTokens.headingInk), at: CGPoint(x: cx, y: y + 16))
            }
        }
        .frame(height: 174)
        .frame(maxWidth: 760)
    }

    private var handPositionKeyboard: some View {
        let rh = Set((spec.rhNotes ?? [60, 62, 64, 65, 67]).map { UInt8(clamping: $0) })
        let lh = Set((spec.lhNotes ?? [48, 50, 52, 53, 55]).map { UInt8(clamping: $0) })
        let whites: [UInt8] = Array(48...72).filter { !PitchHelper.isBlackKey($0) }
        let blacks: [UInt8] = Array(48...72).filter { PitchHelper.isBlackKey($0) }
        let wIdx = Dictionary(uniqueKeysWithValues: whites.enumerated().map { ($0.element, $0.offset) })

        return GeometryReader { geo in
            let w = max(260, geo.size.width)
            let whiteW = w / CGFloat(whites.count)
            let blackW = whiteW * 0.62
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(whites, id: \.self) { m in
                        let fill: Color = rh.contains(m) ? PracticeQuietTokens.rhKeyTint : (lh.contains(m) ? PracticeQuietTokens.lhKeyTint : Color.white)
                        ZStack(alignment: .bottom) {
                            Rectangle().fill(fill).overlay(Rectangle().stroke(PracticeQuietTokens.cardBorder, lineWidth: 0.8))
                            if rh.contains(m) || lh.contains(m) {
                                Text(PitchHelper.latin(m)).font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(PracticeQuietTokens.navy).padding(.bottom, 5)
                            }
                        }
                    }
                }
                ForEach(blacks, id: \.self) { m in
                    if let li = wIdx[m - 1] {
                        let fill: Color = rh.contains(m) ? PracticeQuietTokens.rhBronze : (lh.contains(m) ? PracticeQuietTokens.lhBlue : PracticeQuietTokens.navy)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill).frame(width: blackW, height: 68)
                            .offset(x: CGFloat(li + 1) * whiteW - blackW * 0.5, y: 0)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        }
        .frame(height: 112)
        .frame(maxWidth: 680)
    }
}
