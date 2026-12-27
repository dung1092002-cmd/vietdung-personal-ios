import SwiftUI

/// Offline vector renderer for IELTS Task 1 Map Comparison (Before & After + Compass Rose) & Process Diagrams.
struct IOSTask1MapComparisonView: View {
    let spec: IOSTask1VisualSpec
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                legendItem(fill: EnglishStudioIosTokens.mapNeutralBg, stroke: EnglishStudioIosTokens.mapNeutralStroke, label: "Giữ nguyên")
                legendItem(fill: EnglishStudioIosTokens.mapExpandedBg, stroke: EnglishStudioIosTokens.mapExpandedStroke, label: "Mở rộng / Nâng cấp")
                legendItem(fill: EnglishStudioIosTokens.mapGreenBg, stroke: EnglishStudioIosTokens.mapGreenStroke, label: "Xây mới / Công viên")
                legendItem(fill: EnglishStudioIosTokens.mapWaterBg, stroke: EnglishStudioIosTokens.mapWaterStroke, label: "Sông / Biển")
                Spacer(minLength: 4)
                compassRose
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 225), spacing: 12)], spacing: 12) {
                singleMapPanel(title: "Before (\(spec.MapYearBefore))", zones: spec.MapBefore)
                singleMapPanel(title: "After (\(spec.MapYearAfter))", zones: spec.MapAfter)
            }
        }
    }

    private func legendItem(fill: Color, stroke: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(fill)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(stroke, lineWidth: 1))
                .frame(width: 11, height: 11)
            Text(label).font(.caption2).foregroundStyle(EnglishStudioIosTokens.bodyInk)
        }
    }

    private var compassRose: some View {
        VStack(spacing: 1) {
            Text("N").font(.system(size: 9, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            HStack(spacing: 4) {
                Text("W").font(.system(size: 8, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                Image(systemName: "plus").font(.system(size: 9, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.activeTabInk)
                Text("E").font(.system(size: 8, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
            Text("S").font(.system(size: 9, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
        }
        .padding(5)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func singleMapPanel(title: String, zones: [IOSTask1MapZone]) -> some View {
        VStack(spacing: 6) {
            Text(title).font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            GeometryReader { geo in
                let W = geo.size.width
                let H = geo.size.height
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(EnglishStudioIosTokens.mapRoadFill).frame(width: W, height: 10).offset(x: 0, y: H * 0.48)
                    Rectangle().fill(EnglishStudioIosTokens.mapRoadFill).frame(width: 10, height: H).offset(x: W * 0.48, y: 0)

                    ForEach(Array(zones.enumerated()), id: \.offset) { _, z in
                        let style = zoneColors(z.ChangeKind)
                        let zw = max(46, W * CGFloat(min(0.92, max(0.18, z.W))))
                        let zh = max(26, H * CGFloat(min(0.42, max(0.13, z.H))))
                        let zx = min(W - zw - 3, max(3, W * CGFloat(z.X)))
                        let zy = min(H - zh - 3, max(3, H * CGFloat(z.Y)))
                        Text(z.Label)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(EnglishStudioIosTokens.titleInk)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(3)
                            .frame(width: zw, height: zh)
                            .background(style.fill)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(style.stroke, lineWidth: 1.2))
                            .offset(x: zx, y: zy)
                    }
                }
            }
            .frame(height: 195)
            .background(AppllamaTokens.Semantic.surfaceSubtle.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
        }
    }

    private func zoneColors(_ kind: String) -> (fill: Color, stroke: Color) {
        switch kind.lowercased() {
        case "water": return (EnglishStudioIosTokens.mapWaterBg, EnglishStudioIosTokens.mapWaterStroke)
        case "green", "new": return (EnglishStudioIosTokens.mapGreenBg, EnglishStudioIosTokens.mapGreenStroke)
        case "expanded", "upgraded": return (EnglishStudioIosTokens.mapExpandedBg, EnglishStudioIosTokens.mapExpandedStroke)
        default: return (EnglishStudioIosTokens.mapNeutralBg, EnglishStudioIosTokens.mapNeutralStroke)
        }
    }
}

struct IOSTask1ProcessFlowView: View {
    let spec: IOSTask1VisualSpec
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(spec.IsCyclicalProcess
                 ? "↺ Quy trình khép kín tuần hoàn (\(spec.ProcessSteps.count) giai đoạn lặp lại)"
                 : "→ Quy trình tuyến tính theo thứ tự (\(spec.ProcessSteps.count) bước từ đầu vào đến thành phẩm)")
                .font(fontScale.font(.meta, weight: .semibold))
                .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(EnglishStudioIosTokens.cefrBadgeBg)
                .clipShape(Capsule(style: .continuous))

            ForEach(Array(spec.ProcessSteps.enumerated()), id: \.element.id) { idx, step in
                VStack(spacing: 6) {
                    HStack(alignment: .top, spacing: 10) {
                        Text("Step \(step.StepNo)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(EnglishStudioIosTokens.primaryPillInk)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(EnglishStudioIosTokens.primaryPillBg)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.StageTitle).font(fontScale.font(.subbody, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                            Text(step.Detail).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        }
                        Spacer(minLength: 0)
                    }
                    .appllamaSubPanel()

                    if idx < spec.ProcessSteps.count - 1 {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(EnglishStudioIosTokens.goldAccent)
                            Text("Chuyển sang Bước \(step.StepNo + 1)")
                                .font(.caption2.weight(.medium)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        }
                    } else if spec.IsCyclicalProcess {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .foregroundStyle(EnglishStudioIosTokens.activeTabInk)
                            Text("Quay lại Bước 1 (Chu trình khép kín)")
                                .font(.caption2.weight(.semibold)).foregroundStyle(EnglishStudioIosTokens.activeTabInk)
                        }
                    }
                }
            }
        }
    }
}

struct IOSIeltsTask1FullscreenSheet: View {
    let item: IOSIeltsTask1PromptItem
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    @State private var zoom: CGFloat = 1.25

    var body: some View {
        NavigationStack {
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(item.PromptEn)
                        .font(fontScale.font(.body, weight: .medium))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if let vis = item.Visual {
                        IOSIeltsTask1VisualCanvasView(spec: vis, zoomScale: zoom)
                    }
                }
                .padding()
            }
            .background(AppllamaTokens.Semantic.canvas)
            .navigationTitle("\(item.PromptId) · \(item.VisualTypeLabelVi)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarLeading) {
                    Button("−") { zoom = max(0.75, zoom - 0.25) }
                    Button("100%") { zoom = 1.0 }
                    Button("+") { zoom = min(2.25, zoom + 0.25) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Đóng & Quay lại viết") { dismiss() }
                }
            }
        }
    }
}
