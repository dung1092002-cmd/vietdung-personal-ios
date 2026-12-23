import SwiftUI

struct FinanceDualBarChartCard: View {
    @ObservedObject var ledger: MobileLedgerStore
    let isRegular: Bool

    @State private var windowDays: Int = 7
    @State private var selectedDayKey: String? = nil

    var body: some View {
        Group {
            if ledger.isUnlocked {
                unlockedChartContent
            }
        }
        .onChange(of: ledger.isUnlocked) { unlocked in
            if !unlocked { selectedDayKey = nil }
        }
    }

    private var unlockedChartContent: some View {
        let summary = FinanceChartLogic.evaluate(
            entries: ledger.entries,
            monthlyBudgets: ledger.monthlyBudgetVnd,
            windowDays: windowDays
        )
        let peak = max(1, summary.points.map { max(0, max($0.incomeVnd, $0.expenseVnd)) }.max() ?? 1)
        let selectedPoint = summary.points.first { $0.dayKey == selectedDayKey }
        let hasRefundNegativeDay = summary.points.contains(where: \.hasNegativeExpenseFromRefund)

        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Label("Biểu đồ Thu – Chi \(windowDays) ngày (UTC+7)", systemImage: "chart.bar.xaxis")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Picker("Kỳ Thu Chi", selection: $windowDays) {
                    Text("7 ngày").tag(7)
                    Text("30 ngày").tag(30)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 156)
                .onChange(of: windowDays) { _ in selectedDayKey = nil; AppllamaHaptics.selection() }
            }

            summaryTilesGrid(summary: summary)

            if let pt = selectedPoint {
                selectedDayDetailPanel(point: pt)
            }

            dualBarsPlot(summary: summary, peak: peak)

            HStack(spacing: 14) {
                legendDot(color: AppllamaTokens.Semantic.positive, label: "Thu ròng")
                legendDot(color: AppllamaTokens.Semantic.danger, label: "Chi ròng")
                Text("Chuyển ví nội bộ & tin chờ duyệt không cộng vào Thu/Chi.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if hasRefundNegativeDay {
                Text("Ngày có hoàn chi vượt chi mới được ghi nhận chi ròng âm (không vẽ cột chi giả).")
                    .font(.caption2).foregroundStyle(AppllamaTokens.Semantic.positive)
            }
            if !summary.hasAnyTransactionInWindow {
                Text("Chưa có giao dịch đã chốt trong \(windowDays) ngày này (hiển thị trung thực mức 0 ₫).")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .appllamaCard()
    }

    private func summaryTilesGrid(summary: FinanceChartWindowSummary) -> some View {
        let cols = isRegular
            ? Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
            : Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
        let savingsLabel = summary.savingsRatePercent.map { String(format: "%.1f%%", $0) } ?? "— (0 thu)"
        let budgetLabel: String = {
            guard let bPct = summary.budgetUsedPercent else { return "Chưa đặt hạn mức" }
            return String(format: "%.1f%% tháng %@", bPct, summary.currentMonthKey)
        }()

        return LazyVGrid(columns: cols, spacing: 8) {
            statCell(title: "Thu ròng \(summary.windowDays)N",
                     value: FinanceChartLogic.formatExactVnd(summary.totalIncomeVnd),
                     tone: AppllamaTokens.Semantic.positive)
            statCell(title: "Chi ròng \(summary.windowDays)N",
                     value: FinanceChartLogic.formatExactVnd(summary.totalExpenseVnd),
                     tone: AppllamaTokens.Semantic.danger)
            statCell(title: "Chênh lệch kỳ",
                     value: FinanceChartLogic.formatExactVnd(summary.netDeltaVnd, explicitPlus: true),
                     tone: summary.netDeltaVnd >= 0 ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.danger)
            statCell(title: "Tiết kiệm • Ngân sách",
                     value: "\(savingsLabel) • \(budgetLabel)",
                     tone: .primary)
        }
    }

    private func statCell(title: String, value: String, tone: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.weight(.bold)).foregroundStyle(tone).appllamaTabular().lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func selectedDayDetailPanel(point: FinanceChartDayPoint) -> some View {
        let refundTag = point.hasNegativeExpenseFromRefund ? " (âm do hoàn chi)" : ""
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ngày \(point.dayKey)\(point.isToday ? " (Hôm nay)" : "") • \(point.transactionCount) bút toán")
                    .font(.caption.weight(.bold)).appllamaTabular()
                Text("Thu: \(FinanceChartLogic.formatExactVnd(point.incomeVnd)) • Chi: \(FinanceChartLogic.formatExactVnd(point.expenseVnd))\(refundTag) • Chênh lệch: \(FinanceChartLogic.formatExactVnd(point.netDeltaVnd, explicitPlus: true))")
                    .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
            }
            Spacer()
            Button("Bỏ chọn") { selectedDayKey = nil; AppllamaHaptics.selection() }
                .font(.caption2.weight(.semibold)).buttonStyle(.bordered)
        }
        .appllamaSubPanel()
    }

    private func dualBarsPlot(summary: FinanceChartWindowSummary, peak: Int64) -> some View {
        let is30 = summary.windowDays == 30
        return VStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: is30 ? 2 : 8) {
                ForEach(summary.points) { pt in
                    let picked = selectedDayKey == pt.dayKey
                    Button {
                        selectedDayKey = picked ? nil : pt.dayKey
                        AppllamaHaptics.selection()
                    } label: {
                        VStack(spacing: 4) {
                            HStack(alignment: .bottom, spacing: is30 ? 1 : 3) {
                                singleBar(amount: pt.incomeVnd, peak: peak, color: AppllamaTokens.Semantic.positive, narrow: is30)
                                singleBar(amount: pt.expenseVnd, peak: peak, color: AppllamaTokens.Semantic.danger, narrow: is30)
                            }
                            if pt.hasNegativeExpenseFromRefund {
                                Circle().fill(AppllamaTokens.Semantic.positive).frame(width: 4, height: 4)
                            }
                            if !is30 {
                                Text(pt.shortLabel)
                                    .font(.caption2.weight(pt.isToday || picked ? .bold : .regular))
                                    .foregroundStyle(picked ? AppllamaTokens.Semantic.accent : .secondary)
                                    .appllamaTabular()
                            }
                        }
                        .padding(.horizontal, picked ? 2 : 0)
                        .frame(maxWidth: .infinity, minHeight: 98, alignment: .bottom)
                        .background(picked ? AppllamaTokens.Semantic.surfaceSubtle.opacity(0.75) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Thu chi ngày \(pt.dayKey)")
                    .accessibilityValue("Thu \(FinanceChartLogic.formatExactVnd(pt.incomeVnd)), Chi \(FinanceChartLogic.formatExactVnd(pt.expenseVnd)), Chênh lệch \(FinanceChartLogic.formatExactVnd(pt.netDeltaVnd, explicitPlus: true))")
                    .accessibilityAddTraits(.isButton)
                }
            }
            .frame(height: 102, alignment: .bottom)

            if is30, let first = summary.points.first, let last = summary.points.last {
                let mid = summary.points[summary.points.count / 2]
                HStack {
                    Text(first.shortLabel); Spacer(); Text(mid.shortLabel); Spacer(); Text("\(last.shortLabel) (Nay)")
                }
                .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
            }
        }
    }

    @ViewBuilder
    private func singleBar(amount: Int64, peak: Int64, color: Color, narrow: Bool) -> some View {
        if amount > 0 {
            let ratio = min(1.0, max(0.0, Double(amount) / Double(max(1, peak))))
            RoundedRectangle(cornerRadius: narrow ? 2 : 4, style: .continuous)
                .fill(color)
                .frame(height: max(5, CGFloat(ratio) * 76))
        } else {
            Rectangle()
                .fill(AppllamaTokens.Semantic.hairline)
                .frame(height: 1)
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }
}
