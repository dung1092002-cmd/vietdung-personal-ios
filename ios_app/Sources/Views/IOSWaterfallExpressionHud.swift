import SwiftUI

struct IOSExpressionHudState: Equatable {
    let dynSymbol: String
    let dynLabelVi: String
    let dynLevelIdx: Int
    let dynTrend: Int
    let tempoLabelVi: String
    let tempoTrend: Int
    let liveBpm: Double
    let isSteadyMode: Bool
}

enum IOSWaterfallExpressionEvaluator {
    static let forceLabels = ["pp", "p", "mp", "mf", "f", "ff"]

    static func dynIndex(_ sym: String) -> Int {
        switch sym {
        case "ppp", "pp": return 0
        case "p": return 1
        case "mp": return 2
        case "mf": return 3
        case "f": return 4
        case "ff", "fff": return 5
        default: return 3
        }
    }

    static func evaluate(score: CompiledPianoScore, playheadSec: Double, speedScale: Double, steadyMode: Bool) -> IOSExpressionHudState {
        var dynSym = "mf"; var dynLbl = "Vừa phải"; var tempoLbl = steadyMode ? "Đều nhịp (Tập)" : "Đều nhịp"
        var dynLevel = 3; var dynTrend = 0; var tempoTrend = 0

        for c in score.expressions {
            if c.sec > playheadSec + 0.05 { break }
            if c.kind == "dyn" { dynSym = c.symbol; dynLbl = c.labelVi; dynLevel = dynIndex(c.symbol) }
            else if c.kind == "wedge" { dynTrend = c.trend }
            else if c.kind == "wedge_end" { dynTrend = 0 }
            else if c.kind == "tempo" {
                tempoTrend = steadyMode ? 0 : c.trend
                if steadyMode { tempoLbl = "Đều nhịp (Tập)" }
                else {
                    switch c.symbol {
                    case "rit.": tempoLbl = "Chậm dần (rit.)"
                    case "accel.": tempoLbl = "Nhanh dần (accel.)"
                    case "a tempo": tempoLbl = "Đúng nhịp"
                    default: tempoLbl = "Đều nhịp"
                    }
                }
            }
        }

        var liveBpm = score.baseBpm * speedScale
        if !steadyMode, let m = score.measures.first(where: { playheadSec >= $0.startSec && playheadSec < $0.endSec }), m.endSec - m.startSec > 0.1 {
            liveBpm = min(240, max(24, (m.endBeat - m.startBeat) / (m.endSec - m.startSec) * 60.0 * speedScale))
        }
        return IOSExpressionHudState(dynSymbol: dynSym, dynLabelVi: dynLbl, dynLevelIdx: dynLevel, dynTrend: dynTrend, tempoLabelVi: tempoLbl, tempoTrend: tempoTrend, liveBpm: liveBpm, isSteadyMode: steadyMode)
    }

    static func drawAnticipationLines(ctx: inout GraphicsContext, score: CompiledPianoScore, playheadSec: Double, size: CGSize, lookaheadSec: Double, reserveRightWidth: CGFloat) {
        let pxPerSec = size.height / CGFloat(max(0.5, lookaheadSec))
        var lastY: CGFloat = -999
        var nextPillX: CGFloat = 14
        for c in score.expressions {
            if c.sec <= 0.25 || c.symbol.isEmpty { continue }
            if c.kind != "dyn" && c.kind != "tempo" && c.kind != "wedge" { continue }
            if c.kind == "tempo" && c.symbol == "tempo" { continue }
            let dt = c.sec - playheadSec
            if dt < -0.06 || dt > lookaheadSec { continue }
            let y = size.height - CGFloat(dt) * pxPerSec
            if y < 18 || y > size.height - 18 { continue }

            let edgeFade = min(1.0, max(0.20, Double(min((y - 18) / 28.0, (size.height - 18 - y) / 22.0))))
            let accentCol: Color = c.kind == "tempo" ? WaterfallStudioTokens.tempoInk
                : (c.kind == "wedge" ? (c.trend > 0 ? WaterfallStudioTokens.goldInk : WaterfallStudioTokens.cyanInk)
                   : (dynIndex(c.symbol) >= 4 ? WaterfallStudioTokens.goldInk : (dynIndex(c.symbol) <= 1 ? WaterfallStudioTokens.cyanInk : WaterfallStudioTokens.brightInk)))
            let sameRow = abs(y - lastY) < 25

            ctx.drawLayer { layer in
                layer.opacity = edgeFade
                if !sameRow {
                    var lp = Path(); lp.move(to: CGPoint(x: 0, y: y)); lp.addLine(to: CGPoint(x: size.width, y: y))
                    layer.stroke(lp, with: .color(accentCol.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                    nextPillX = 14; lastY = y
                }
                let approxW = CGFloat(c.symbol.count * 7 + c.labelVi.count * 7 + 30)
                if nextPillX + approxW < size.width - reserveRightWidth {
                    let pr = CGRect(x: nextPillX, y: y - 11.5, width: approxW, height: 23)
                    let pillPath = Path(roundedRect: pr, cornerRadius: 11.5)
                    layer.fill(pillPath, with: .color(WaterfallStudioTokens.cuePillBg))
                    layer.stroke(pillPath, with: .color(accentCol.opacity(0.85)), lineWidth: 1)
                    let combined = Text(c.symbol).font(.system(size: 11.5, weight: .bold, design: .serif)).italic().foregroundColor(accentCol)
                        + Text("  \(c.labelVi)").font(.system(size: 10.5, weight: .semibold)).foregroundColor(WaterfallStudioTokens.brightInk)
                    layer.draw(combined, at: CGPoint(x: pr.midX, y: pr.midY))
                    nextPillX = pr.maxX + 8
                }
            }
        }
    }
}

/// Top-right floating "HƯỚNG DẪN LỰC & NHỊP" coaching HUD card matching PC WaterfallExpressionHud.cs.
struct IOSWaterfallExpressionCardView: View {
    let state: IOSExpressionHudState
    let isCompact: Bool

    var body: some View {
        let symColor: Color = state.dynLevelIdx >= 4 ? WaterfallStudioTokens.goldInk : (state.dynLevelIdx <= 1 ? WaterfallStudioTokens.cyanInk : WaterfallStudioTokens.brightInk)
        let badge: String = state.isSteadyMode ? "Đều nhịp tập" : (state.dynTrend > 0 ? "Mạnh dần ↗" : (state.dynTrend < 0 ? "Nhẹ dần ↘" : ""))

        if isCompact {
            HStack(spacing: 8) {
                Text(state.dynSymbol).font(.system(size: 15, weight: .bold, design: .serif)).italic().foregroundStyle(symColor)
                Text(state.dynLabelVi).font(.caption2.weight(.semibold)).foregroundStyle(WaterfallStudioTokens.brightInk)
                Text("•").foregroundStyle(WaterfallStudioTokens.mutedInk)
                Text(state.tempoLabelVi).font(.caption2.weight(.medium)).foregroundStyle(WaterfallStudioTokens.tempoInk)
                Text("\(Int(state.liveBpm.rounded())) BPM").font(.caption2.weight(.bold)).foregroundStyle(WaterfallStudioTokens.cyanInk).appllamaTabular()
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(WaterfallStudioTokens.hudCardBg)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(WaterfallStudioTokens.hudCardBorder, lineWidth: 1))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("HƯỚNG DẪN LỰC & NHỊP")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(WaterfallStudioTokens.headerInk)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(state.dynSymbol)
                        .font(.system(size: 22, weight: .bold, design: .serif)).italic()
                        .foregroundStyle(symColor)
                    Text(state.dynLabelVi)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(WaterfallStudioTokens.brightInk)
                    Spacer(minLength: 4)
                    if !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(state.dynTrend > 0 ? WaterfallStudioTokens.goldInk : (state.dynTrend < 0 ? WaterfallStudioTokens.cyanInk : WaterfallStudioTokens.mutedInk))
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(WaterfallStudioTokens.trendBg)
                            .clipShape(Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).stroke(WaterfallStudioTokens.trendBorder, lineWidth: 0.9))
                    }
                }

                HStack(spacing: 3) {
                    ForEach(0..<6, id: \.self) { idx in
                        VStack(spacing: 2) {
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(idx <= state.dynLevelIdx ? WaterfallStudioTokens.segColors[idx] : WaterfallStudioTokens.segIdle)
                                .frame(height: 6.5)
                            Text(IOSWaterfallExpressionEvaluator.forceLabels[idx])
                                .font(.system(size: 9.5, weight: idx == state.dynLevelIdx ? .semibold : .regular))
                                .foregroundStyle(idx == state.dynLevelIdx ? WaterfallStudioTokens.goldInk : WaterfallStudioTokens.mutedInk)
                        }.frame(maxWidth: .infinity)
                    }
                }

                Rectangle().fill(WaterfallStudioTokens.hudCardBorder.opacity(0.65)).frame(height: 1)

                HStack(spacing: 6) {
                    Image(systemName: "speedometer")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(WaterfallStudioTokens.cyanInk)
                    Text(state.tempoLabelVi)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(state.tempoTrend != 0 ? WaterfallStudioTokens.brightInk : WaterfallStudioTokens.mutedInk)
                    Spacer()
                    Text("\(Int(state.liveBpm.rounded())) BPM")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(WaterfallStudioTokens.cyanInk)
                        .appllamaTabular()
                }
            }
            .padding(.horizontal, 13).padding(.vertical, 9)
            .frame(width: 268)
            .background(WaterfallStudioTokens.hudCardBg)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(WaterfallStudioTokens.hudCardBorder, lineWidth: 1))
        }
    }
}

/// Interactive dark-studio timeline scrubber with A–B loop capsule & elapsed clock matching PC WaterfallTimelineControl.cs.
struct IOSWaterfallTimelineScrubber: View {
    let currentMeasure: Int
    let totalMeasures: Int
    let currentSec: Double
    let totalSec: Double
    let loopStartFrac: Double?
    let loopEndFrac: Double?
    let loopA: Int?
    let loopB: Int?
    let onSeekFraction: (Double) -> Void

    var body: some View {
        let clampedSec = max(0, currentSec)
        let denom = max(0.5, totalSec)
        let frac = min(1.0, max(0.0, clampedSec / denom))
        let midLabel: String = {
            if let a = loopA, let b = loopB { return "A–B (\(a)–\(b))" }
            if let a = loopA { return "A = Ô \(a)" }
            return "A–B Lặp đoạn"
        }()

        VStack(spacing: 3) {
            HStack {
                Text("Ô \(max(1, currentMeasure))/\(max(1, totalMeasures))").appllamaTabular()
                Spacer()
                Text(midLabel).foregroundStyle((loopA != nil || loopB != nil) ? WaterfallStudioTokens.cyanInk : WaterfallStudioTokens.mutedInk)
                Spacer()
                Text(Self.formatClock(clampedSec)).appllamaTabular()
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(WaterfallStudioTokens.mutedInk)

            GeometryReader { geo in
                let w = max(60, geo.size.width)
                ZStack(alignment: .leading) {
                    Capsule().fill(WaterfallStudioTokens.trackBg).frame(height: 5)
                    Capsule().fill(WaterfallStudioTokens.trackProgress).frame(width: max(4, w * frac), height: 5)
                    if let sf = loopStartFrac {
                        let ef = max(sf, loopEndFrac ?? sf)
                        let lx = w * min(1, max(0, sf))
                        let rw = max(8, w * min(1, max(0, ef)) - lx)
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(WaterfallStudioTokens.loopFill)
                            .overlay(RoundedRectangle(cornerRadius: 3.5, style: .continuous).stroke(WaterfallStudioTokens.loopBorder, lineWidth: 1.1))
                            .frame(width: rw, height: 11)
                            .offset(x: lx)
                    }
                    Circle().fill(WaterfallStudioTokens.thumbFill).frame(width: 11, height: 11)
                        .offset(x: min(w - 11, max(0, w * frac - 5.5)))
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { val in
                    onSeekFraction(min(1.0, max(0.0, Double(val.location.x / w))))
                })
            }.frame(height: 14)
        }
    }

    private static func formatClock(_ sec: Double) -> String {
        let s = max(0, Int(sec.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
