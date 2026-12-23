import SwiftUI

struct StudyActivityChartCard: View {
    @ObservedObject var study: StandaloneSeedStore
    let pianoTakes: [PianoTakeRecord]

    @State private var windowDays: Int = 7
    @State private var selectedDayKey: String? = nil

    var body: some View {
        let summary = StudyChartLogic.evaluate(progress: study.progress, pianoTakes: pianoTakes, windowDays: windowDays)
        let peak = max(1, summary.points.map(\.totalUnits).max() ?? 1)
        let selectedPoint = summary.points.first { $0.dayKey == selectedDayKey }

        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack(spacing: 8) {
                Label("Nhịp học tập \(windowDays) ngày lịch VN", systemImage: "chart.bar.doc.horizontal")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Menu {
                    Button("Tắt mục tiêu ngày") { study.updateDailyGoalTarget(nil) }
                    ForEach([1, 2, 3, 5], id: \.self) { g in
                        Button("Mục tiêu: \(g) mục/ngày") { study.updateDailyGoalTarget(g) }
                    }
                } label: {
                    Label(summary.dailyGoalTarget.map { "Mục tiêu \($0)/ngày" } ?? "Đặt mục tiêu",
                          systemImage: "target")
                        .font(.caption2.weight(.semibold))
                }
                .buttonStyle(.bordered)

                Picker("Khoảng ngày", selection: $windowDays) {
                    Text("7 ngày").tag(7)
                    Text("30 ngày").tag(30)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 156)
                .onChange(of: windowDays) { _ in selectedDayKey = nil; AppllamaHaptics.selection() }
            }

            metricsRow(summary: summary)

            if let pt = selectedPoint {
                selectedDayBanner(point: pt, goal: summary.dailyGoalTarget)
            }

            barsArea(summary: summary, peak: peak)

            if summary.totalUnits == 0 {
                Text(summary.hasLegacyUntimedProgress
                     ? "Tiến độ tích lũy trước đây được giữ nguyên 100%. Biểu đồ không tạo ngày giả cho lịch sử cũ và sẽ ghi nhận chính xác từng ngày bạn học từ hôm nay."
                     : "Chưa có hoạt động học tập có dấu ngày trong \(windowDays) ngày qua — hoàn thành bài hôm nay hoặc thu 1 bản Piano để bắt đầu chuỗi ngày.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .appllamaCard()
    }

    private func metricsRow(summary: StudyChartWindowSummary) -> some View {
        let trendStr: String = {
            if let pct = summary.trendPercent {
                let sign = pct >= 0 ? "+" : ""
                return String(format: "%@%.0f%% so kỳ trước", sign, pct)
            }
            if summary.trendDeltaUnits > 0 { return "+\(summary.trendDeltaUnits) mục mới" }
            return "Kỳ trước: 0 mục"
        }()

        return HStack(spacing: 10) {
            metricPill(title: "Bài xong", value: "\(summary.totalLessons) bài")
            metricPill(title: "Hoạt động", value: "\(summary.totalActivities) mục")
            if let gPct = summary.goalAchievementPercent {
                metricPill(title: "Đạt mục tiêu", value: String(format: "%.0f%%", min(999, gPct)))
            }
            metricPill(title: "Xu hướng", value: trendStr)
        }
    }

    private func metricPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.weight(.bold)).appllamaTabular().lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func selectedDayBanner(point: StudyChartDayPoint, goal: Int?) -> some View {
        let goalText: String = {
            guard let g = goal, g > 0 else { return "" }
            let pct = Int((Double(point.totalUnits) * 100.0 / Double(g)).rounded())
            return " • \(pct)% mục tiêu ngày"
        }()
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ngày \(point.dayKey)\(point.isToday ? " (Hôm nay)" : "")\(goalText)")
                    .font(.caption.weight(.bold)).appllamaTabular()
                Text("Tiếng Anh: \(point.englishLessonsCount) bài • Piano: \(point.pianoLessonsCount) bài, \(point.pianoTakesCount) bản thu • Từ SRS: \(point.masteredWordsCount) • Nháp IELTS: \(point.essayDraftsCount)")
                    .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
            }
            Spacer()
            Button("Bỏ chọn") { selectedDayKey = nil; AppllamaHaptics.selection() }
                .font(.caption2.weight(.semibold)).buttonStyle(.bordered)
        }
        .appllamaSubPanel()
    }

    private func barsArea(summary: StudyChartWindowSummary, peak: Int) -> some View {
        let is30 = summary.windowDays == 30
        return VStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: is30 ? 3 : 8) {
                ForEach(Array(summary.points.enumerated()), id: \.element.id) { idx, pt in
                    let isPicked = selectedDayKey == pt.dayKey
                    Button {
                        selectedDayKey = isPicked ? nil : pt.dayKey
                        AppllamaHaptics.selection()
                    } label: {
                        VStack(spacing: 4) {
                            if pt.totalUnits > 0 {
                                RoundedRectangle(cornerRadius: is30 ? 3 : 5, style: .continuous)
                                    .fill(isPicked ? AppllamaTokens.Semantic.positive : (pt.isToday ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Semantic.accent))
                                    .frame(height: max(6, CGFloat(Double(pt.totalUnits) / Double(peak)) * 78))
                            } else {
                                Rectangle()
                                    .fill(isPicked ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.hairline)
                                    .frame(height: isPicked ? 4 : 1)
                            }
                            if !is30 {
                                Text(pt.shortLabel)
                                    .font(.caption2.weight(pt.isToday || isPicked ? .bold : .regular))
                                    .foregroundStyle(isPicked ? AppllamaTokens.Semantic.accent : .secondary)
                                    .appllamaTabular()
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Học tập ngày \(pt.dayKey)")
                    .accessibilityValue("\(pt.lessonsCompleted) bài hoàn thành, \(pt.activitiesCount) hoạt động")
                    .accessibilityAddTraits(.isButton)
                }
            }
            .frame(height: 100, alignment: .bottom)

            if is30, let first = summary.points.first, let last = summary.points.last {
                let mid = summary.points[summary.points.count / 2]
                HStack {
                    Text(first.shortLabel)
                    Spacer()
                    Text(mid.shortLabel)
                    Spacer()
                    Text("\(last.shortLabel) (Nay)")
                }
                .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
            }
        }
    }
}
