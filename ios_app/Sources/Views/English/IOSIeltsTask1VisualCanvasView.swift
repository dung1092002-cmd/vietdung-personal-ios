import SwiftUI

/// Native SwiftUI vector renderer for IELTS Academic Writing Task 1 visuals (adaptive Light & Dark axes, labels & series).
struct IOSIeltsTask1VisualCanvasView: View {
    let spec: IOSTask1VisualSpec
    var zoomScale: CGFloat = 1.0
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(spec.ChartTitle)
                .font(fontScale.font(.cardTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
            if !spec.SubtitleUnit.isEmpty {
                Text(spec.SubtitleUnit)
                    .font(fontScale.font(.meta))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }

            ScrollView(.horizontal, showsIndicators: zoomScale > 1.05) {
                coreVisual
                    .scaleEffect(zoomScale, anchor: .topLeading)
                    .frame(
                        minWidth: zoomScale > 1.02 ? 520 * zoomScale : nil,
                        minHeight: zoomScale > 1.02 ? 270 * zoomScale : nil,
                        alignment: .topLeading
                    )
            }

            if !spec.SourceCaptionVi.isEmpty {
                Text(spec.SourceCaptionVi)
                    .font(fontScale.font(.meta, italic: true))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
        }
        .appllamaCard()
    }

    @ViewBuilder
    private var coreVisual: some View {
        switch spec.VisualType {
        case "GroupedBar":
            cartesianChart(isLine: false)
        case "LineGraph":
            cartesianChart(isLine: true)
        case "PiePair":
            pieGroupView(spec.Pies)
        case "DataTable":
            if let table = spec.Table { dataTableView(table) }
        case "MixedChart":
            VStack(alignment: .leading, spacing: 14) {
                let isYears = spec.Categories.count >= 4 && spec.Categories.allSatisfy { Int($0.trimmingCharacters(in: .whitespaces)) != nil && $0.trimmingCharacters(in: .whitespaces).count == 4 }
                cartesianChart(isLine: isYears)
                Divider()
                if let table = spec.Table, table.Rows.count >= 2 {
                    dataTableView(table)
                } else if !spec.Pies.isEmpty {
                    pieGroupView(spec.Pies)
                }
            }
        case "MapBeforeAfter":
            IOSTask1MapComparisonView(spec: spec)
        default:
            IOSTask1ProcessFlowView(spec: spec)
        }
    }

    private func legendRow(_ names: [String]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 8)], alignment: .leading, spacing: 6) {
            ForEach(Array(names.enumerated()), id: \.offset) { idx, name in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(EnglishStudioIosTokens.seriesColor(idx))
                        .frame(width: 12, height: 12)
                    Text(name)
                        .font(fontScale.font(.meta, weight: .semibold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                        .lineLimit(1)
                }
            }
        }
    }

    private func cartesianChart(isLine: Bool) -> some View {
        let yMin = spec.YMin
        let yMax = max(yMin + 1, spec.YMax)
        let step = spec.YStep > 0 ? spec.YStep : max(5, ((yMax - yMin) / 5.0).rounded())
        var ticks: [Double] = []
        var cur = yMin
        while cur <= yMax + 0.001 { ticks.append(cur); cur += step }
        let axisCol = EnglishStudioIosTokens.chartAxisInk
        let valCol = EnglishStudioIosTokens.titleInk

        return VStack(alignment: .leading, spacing: 8) {
            legendRow(spec.Series.map(\.Name))
            Canvas { ctx, size in
                let L: CGFloat = 46, R: CGFloat = 18, T: CGFloat = 18, B: CGFloat = 38
                let plotW = max(120, size.width - L - R)
                let plotH = max(120, size.height - T - B)

                for tv in ticks {
                    let ratio = CGFloat((tv - yMin) / (yMax - yMin))
                    let py = T + plotH * (1 - ratio)
                    var p = Path()
                    p.move(to: CGPoint(x: L, y: py))
                    p.addLine(to: CGPoint(x: size.width - R, y: py))
                    ctx.stroke(p, with: .color(axisCol.opacity(abs(tv - yMin) < 0.001 ? 0.65 : 0.24)), lineWidth: abs(tv - yMin) < 0.001 ? 1.3 : 0.8)
                    ctx.draw(Text(Self.fmt(tv)).font(.caption2).foregroundColor(axisCol), at: CGPoint(x: L - 8, y: py), anchor: .trailing)
                }
                var yAxis = Path()
                yAxis.move(to: CGPoint(x: L, y: T))
                yAxis.addLine(to: CGPoint(x: L, y: T + plotH))
                ctx.stroke(yAxis, with: .color(axisCol.opacity(0.65)), lineWidth: 1.2)

                let catCount = max(1, spec.Categories.count)
                let serCount = max(1, spec.Series.count)
                let slotW = plotW / CGFloat(catCount)

                if !isLine {
                    let barW = min(34, (slotW * 0.72) / CGFloat(serCount) - 3)
                    for c in 0..<catCount {
                        let groupW = barW * CGFloat(serCount) + 3 * CGFloat(max(0, serCount - 1))
                        let startX = L + CGFloat(c) * slotW + (slotW - groupW) / 2
                        for s in 0..<spec.Series.count where c < spec.Series[s].Values.count {
                            let val = spec.Series[s].Values[c]
                            let bh = max(2, plotH * CGFloat(min(1, max(0, (val - yMin) / (yMax - yMin)))))
                            let bx = startX + CGFloat(s) * (barW + 3)
                            let by = T + plotH - bh
                            let rect = CGRect(x: bx, y: by, width: max(6, barW), height: bh)
                            ctx.fill(Path(roundedRect: rect, cornerRadius: 2.5), with: .color(EnglishStudioIosTokens.seriesColor(s)))
                            ctx.draw(Text(Self.fmt(val)).font(.system(size: 10, weight: .bold)).foregroundColor(valCol), at: CGPoint(x: rect.midX, y: by - 8), anchor: .center)
                        }
                        ctx.draw(Text(spec.Categories[c]).font(.caption2.weight(.medium)).foregroundColor(axisCol), at: CGPoint(x: L + CGFloat(c) * slotW + slotW / 2, y: T + plotH + 14), anchor: .center)
                    }
                } else {
                    let insetX: CGFloat = 22
                    let span = max(40, plotW - insetX * 2)
                    for s in 0..<spec.Series.count {
                        var line = Path()
                        let col = EnglishStudioIosTokens.seriesColor(s)
                        for c in 0..<catCount where c < spec.Series[s].Values.count {
                            let px = L + (catCount == 1 ? plotW / 2 : insetX + CGFloat(c) * (span / CGFloat(catCount - 1)))
                            let val = spec.Series[s].Values[c]
                            let py = T + plotH * (1 - CGFloat(min(1, max(0, (val - yMin) / (yMax - yMin)))))
                            if c == 0 { line.move(to: CGPoint(x: px, y: py)) } else { line.addLine(to: CGPoint(x: px, y: py)) }
                        }
                        ctx.stroke(line, with: .color(col), lineWidth: 2.4)
                        for c in 0..<catCount where c < spec.Series[s].Values.count {
                            let px = L + (catCount == 1 ? plotW / 2 : insetX + CGFloat(c) * (span / CGFloat(catCount - 1)))
                            let val = spec.Series[s].Values[c]
                            let py = T + plotH * (1 - CGFloat(min(1, max(0, (val - yMin) / (yMax - yMin)))))
                            ctx.fill(Path(ellipseIn: CGRect(x: px - 3.5, y: py - 3.5, width: 7, height: 7)), with: .color(col))
                            let dy: CGFloat = (s % 2 == 0) ? -11 : 11
                            ctx.draw(Text(Self.fmt(val)).font(.system(size: 10, weight: .semibold)).foregroundColor(col), at: CGPoint(x: px, y: min(T + plotH - 8, max(10, py + dy))), anchor: .center)
                        }
                    }
                    for c in 0..<catCount {
                        let px = L + (catCount == 1 ? plotW / 2 : insetX + CGFloat(c) * (span / CGFloat(catCount - 1)))
                        ctx.draw(Text(spec.Categories[c]).font(.caption2.weight(.medium)).foregroundColor(axisCol), at: CGPoint(x: px, y: T + plotH + 14), anchor: .center)
                    }
                }
            }
            .frame(minWidth: 320, idealWidth: 500, minHeight: 245, maxHeight: 270)
            if !spec.XAxisLabel.isEmpty || !spec.YAxisLabel.isEmpty {
                Text("Trục tung: \(spec.YAxisLabel)   •   Trục hoành: \(spec.XAxisLabel)")
                    .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
        }
    }

    private func pieGroupView(_ pies: [IOSTask1PieChartSpec]) -> some View {
        let labels = pies.first?.SliceLabels ?? []
        return VStack(alignment: .leading, spacing: 10) {
            legendRow(labels)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 14)], spacing: 14) {
                ForEach(Array(pies.enumerated()), id: \.offset) { _, pie in
                    VStack(spacing: 6) {
                        Text(pie.Subtitle).font(fontScale.font(.subbody, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        Canvas { ctx, size in
                            let center = CGPoint(x: size.width / 2, y: size.height / 2)
                            let radius = min(size.width, size.height) * 0.44
                            let total = max(1, pie.SlicePercentages.reduce(0, +))
                            var startDeg = -90.0
                            for i in 0..<pie.SlicePercentages.count {
                                let sweep = (pie.SlicePercentages[i] / total) * 360.0
                                var wedge = Path()
                                wedge.move(to: center)
                                wedge.addArc(center: center, radius: radius, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweep), clockwise: false)
                                wedge.closeSubpath()
                                ctx.fill(wedge, with: .color(EnglishStudioIosTokens.seriesColor(i)))
                                ctx.stroke(wedge, with: .color(AppllamaTokens.Semantic.surfaceElevated), lineWidth: 1.4)
                                startDeg += sweep
                            }
                        }
                        .frame(width: 146, height: 146)
                        VStack(spacing: 2) {
                            ForEach(0..<min(pie.SliceLabels.count, pie.SlicePercentages.count), id: \.self) { i in
                                Text("\(pie.SliceLabels[i]): \(Self.fmt(pie.SlicePercentages[i]))%")
                                    .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                            }
                        }
                    }
                }
            }
        }
    }

    private func dataTableView(_ table: IOSTask1TableSpec) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !table.Title.isEmpty {
                Text("\(table.Title) \(table.UnitNote.isEmpty ? "" : "(\(table.UnitNote))")")
                    .font(fontScale.font(.meta, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(table.Columns.enumerated()), id: \.offset) { cIdx, col in
                        Text(col).font(fontScale.font(.meta, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: cIdx == 0 ? .leading : .trailing)
                            .padding(.horizontal, 8).padding(.vertical, 7)
                    }
                }
                .background(EnglishStudioIosTokens.tableHeaderBg)

                ForEach(Array(table.Rows.enumerated()), id: \.offset) { rIdx, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { cIdx, cell in
                            Text(cell)
                                .font(fontScale.font(.meta, weight: cIdx == 0 ? .semibold : .regular, monospaced: cIdx > 0))
                                .foregroundStyle(EnglishStudioIosTokens.titleInk)
                                .frame(maxWidth: .infinity, alignment: cIdx == 0 ? .leading : .trailing)
                                .padding(.horizontal, 8).padding(.vertical, 6)
                        }
                    }
                    .background(rIdx.isMultiple(of: 2) ? Color.clear : AppllamaTokens.Semantic.surfaceSubtle)
                    Divider()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
        }
    }

    static func fmt(_ v: Double) -> String {
        abs(v - v.rounded()) < 0.01 ? String(Int(v.rounded())) : String(format: "%.1f", v)
    }
}
