import SwiftUI

/// Dark-Studio falling-notes stage canvas with beat grid, anticipation guide lines, velocity-coded bars + accent chevrons,
/// impact sparkles, Chord HUD, Pedal badge, and top-right "HƯỚNG DẪN LỰC & NHỊP" coaching card.
struct WaterfallFallingStageCanvasView: View {
    let score: CompiledPianoScore
    let bars: [WaterfallNoteBar]
    let hudState: IOSExpressionHudState
    let playheadSec: Double
    let lookaheadSec: Double
    let transpose: Int
    let countInLeft: Int
    let pedalVisualDown: Bool
    let showNoteLabels: Bool
    let width: CGFloat
    let fallH: CGFloat

    var body: some View {
        let chordHud = IOSChordHarmonyAnalyzer.hudAt(score: score, sec: max(0, playheadSec), transpose: transpose)
        let compactHud = width < 720
        ZStack {
            Canvas { ctx, size in
                let pxPerSec = size.height / CGFloat(lookaheadSec)
                let g = WaterfallTimelineGeometry.keyMetrics(width: size.width)
                for cOct: UInt8 in [24, 36, 48, 60, 72, 84, 96] {
                    if let idx = g.whiteIndex[cOct] {
                        let x = CGFloat(idx) * g.whiteW
                        var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        ctx.stroke(p, with: .color(AppllamaTokens.Primitive.studioBorder.opacity(0.34)), lineWidth: 1)
                    }
                }
                for fOct: UInt8 in [29, 41, 53, 65, 77, 89, 101] {
                    if let idx = g.whiteIndex[fOct] {
                        let x = CGFloat(idx) * g.whiteW
                        var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        ctx.stroke(p, with: .color(WaterfallStudioTokens.subGridLine), lineWidth: 1)
                    }
                }
                var bt = floor(max(-2.0, playheadSec) / 0.8) * 0.8
                while bt <= playheadSec + lookaheadSec + 0.4 {
                    let y = size.height - CGFloat(bt - playheadSec) * pxPerSec
                    if y > 2 && y < size.height - 2 {
                        var bp = Path(); bp.move(to: CGPoint(x: 0, y: y)); bp.addLine(to: CGPoint(x: size.width, y: y))
                        ctx.stroke(bp, with: .color(WaterfallStudioTokens.beatGridLine), lineWidth: 1)
                    }
                    bt += 0.8
                }

                IOSWaterfallExpressionEvaluator.drawAnticipationLines(ctx: &ctx, score: score, playheadSec: playheadSec, size: size, lookaheadSec: lookaheadSec, reserveRightWidth: compactHud ? 20 : 292)

                var hitNotes: [(UInt8, Bool)] = []
                for bar in bars {
                    let dtStart = bar.startSec - playheadSec
                    let dtEnd = (bar.startSec + bar.durationSec) - playheadSec
                    if dtEnd < -0.05 || dtStart > lookaheadSec { continue }
                    let hitting = playheadSec >= bar.startSec && playheadSec <= bar.startSec + bar.durationSec
                    let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: bar.note, width: size.width)
                    if hitting {
                        hitNotes.append((bar.note, bar.isRightHand))
                        let beamCol = bar.isRightHand ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioAqua
                        ctx.fill(Path(CGRect(x: nx - 2, y: size.height * 0.25, width: nw + 4, height: size.height * 0.75)), with: .color(beamCol.opacity(0.16)))
                    }
                    let bottomY = min(size.height, size.height - CGFloat(max(0, dtStart)) * pxPerSec)
                    let topY = max(0, size.height - CGFloat(dtEnd) * pxPerSec)
                    let barH = max(14, bottomY - topY)
                    drawExpressiveBar(ctx: &ctx, rect: CGRect(x: nx, y: bottomY - barH, width: nw, height: barH), bar: bar, hitting: hitting)
                }

                let phase = abs(sin(playheadSec * 9.0))
                for (hn, isRh) in hitNotes {
                    let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: hn, width: size.width)
                    let cx = nx + nw * 0.5; let gw = max(38, nw * 2.8)
                    let col = isRh ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioIce
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - gw * 0.5, y: size.height - 20, width: gw, height: 34 + CGFloat(phase * 8))), with: .color(col.opacity(0.32)))
                    for i in 0..<4 {
                        let ox = CGFloat(i - 2) * 7.5 + CGFloat(sin(Double(hn) * 1.7 + Double(i) * 2.1) * 4.5)
                        let oy = -8 - CGFloat((i * 7 + Int(phase * 14)) % 26)
                        ctx.fill(Path(ellipseIn: CGRect(x: cx + ox, y: size.height + oy, width: 2.6, height: 2.6)), with: .color(col.opacity(0.85)))
                    }
                }
                ctx.fill(Path(CGRect(x: 0, y: size.height - 2, width: size.width, height: 2)), with: .color(AppllamaTokens.Primitive.studioBorder))
            }

            VStack {
                HStack(alignment: .top) {
                    Spacer()
                    if let ch = chordHud {
                        Text(countInLeft > 0 ? "Đếm nhịp vào: \(max(1, 5 - countInLeft))" : "Hợp âm: \(ch.chordSymbol) (\(ch.roman))  •  \(ch.keyLabel)")
                            .font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 13).padding(.vertical, 6)
                            .background(AppllamaTokens.Primitive.studioRow1.opacity(0.88))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
                    }
                    Spacer()
                }.padding(.top, 10)
                Spacer()
                HStack(alignment: .bottom) {
                    Label(pedalVisualDown ? "Pedal: Đang giữ ngân" : "Pedal: Nhả", systemImage: "waveform")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(pedalVisualDown ? AppllamaTokens.Primitive.studioIce : .white.opacity(0.68))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(AppllamaTokens.Primitive.studioRow1.opacity(pedalVisualDown ? 0.92 : 0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(pedalVisualDown ? AppllamaTokens.Primitive.studioAqua : AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
                    Spacer()
                    if compactHud { IOSWaterfallExpressionCardView(state: hudState, isCompact: true) }
                }.padding(.horizontal, 12).padding(.bottom, 10)
            }
            if !compactHud {
                VStack { HStack { Spacer(); IOSWaterfallExpressionCardView(state: hudState, isCompact: false).padding(.top, 10).padding(.trailing, 14) }; Spacer() }
            }
        }.frame(width: width, height: fallH)
    }

    private func drawExpressiveBar(ctx: inout GraphicsContext, rect: CGRect, bar: WaterfallNoteBar, hitting: Bool) {
        let vel = Int(bar.velocity)
        let isStrong = bar.isAccent || vel >= 92
        let isSoft = !isStrong && vel < 62
        var velOp = isStrong ? 1.0 : (isSoft ? min(0.72, max(0.56, 0.56 + (Double(vel) / 62.0) * 0.16)) : min(0.94, max(0.84, 0.84 + (Double(vel - 62) / 30.0) * 0.10)))
        if hitting { velOp = min(1.0, velOp + 0.16) }
        let haloPad: CGFloat = isStrong ? 5.5 : (isSoft ? 2.0 : 3.8)
        let rad = min(6, max(3, rect.width * 0.34))
        let fill = bar.isRightHand ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioIce
        let rim = bar.isRightHand ? WaterfallStudioTokens.goldRim : WaterfallStudioTokens.silverRim

        if !isSoft {
            ctx.fill(Path(roundedRect: rect.insetBy(dx: -haloPad, dy: -haloPad * 0.7), cornerRadius: rad + 3), with: .color(fill.opacity(0.15 * velOp)))
        }
        ctx.fill(Path(roundedRect: rect.insetBy(dx: -haloPad * 0.45, dy: -haloPad * 0.35), cornerRadius: rad + 1.5), with: .color(fill.opacity(0.26 * velOp)))
        let bodyPath = Path(roundedRect: rect, cornerRadius: rad)
        ctx.fill(bodyPath, with: .color(fill.opacity(0.96 * velOp)))
        ctx.stroke(bodyPath, with: .color(rim.opacity(isStrong ? 0.95 : 0.55)), lineWidth: isStrong ? 1.25 : 0.85)

        if isStrong && rect.width >= 8 && rect.height >= 26 {
            let cy = rect.maxY - (showNoteLabels ? 19 : 7)
            var chev = Path()
            chev.move(to: CGPoint(x: rect.midX - 2.8, y: cy - 2.4))
            chev.addLine(to: CGPoint(x: rect.midX + 2.6, y: cy))
            chev.addLine(to: CGPoint(x: rect.midX - 2.8, y: cy + 2.4))
            ctx.stroke(chev, with: .color(AppllamaTokens.Primitive.obsidian950), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        if showNoteLabels && rect.width >= 8 && rect.height >= 15 {
            let label = Text(PitchHelper.latin(bar.note).filter { !$0.isNumber })
                .font(.system(size: min(10.5, max(7.5, rect.width * 0.46)), weight: .bold))
                .foregroundColor(AppllamaTokens.Primitive.obsidian950)
            ctx.draw(label, at: CGPoint(x: rect.midX, y: max(rect.minY + 7, rect.maxY - 8)))
        }
    }
}
