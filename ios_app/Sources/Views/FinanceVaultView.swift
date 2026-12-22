import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct FinanceVaultView: View {
    @ObservedObject var ledger: MobileLedgerStore
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var searchQuery: String = ""
    @State private var showAddSheet: Bool = false
    @State private var showShortcutGuide: Bool = false
    @State private var entryPendingReversal: MobileLedgerEntry?
    @State private var confirmReversal: Bool = false
    @State private var budgetInput: String = ""
    @State private var rawSmsPaste: String = ""
    @State private var notice: String = ""

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                if !ledger.isUnlocked {
                    biometricOneWayGateCard
                } else {
                    if !ledger.latestWebhookBanner.isEmpty {
                        Label(ledger.latestWebhookBanner, systemImage: "bolt.badge.checkmark.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppllamaTokens.Semantic.positive)
                            .appllamaCard(padding: AppllamaTokens.Space.s12)
                    }
                    walletOverviewBento(isRegular: isRegular)
                    sevenDayExpenseChartCard
                    pendingBankAlertsSection
                    budgetAndAutoBankSection
                    transactionHistorySection
                    if !notice.isEmpty {
                        Text(notice).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .appllamaReadableColumn(isRegular: isRegular, maxWidth: 960)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Thu chi cá nhân")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchQuery, prompt: "Tìm ghi chú, ngày hoặc ví...")
        .toolbar {
            if ledger.isUnlocked {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { showAddSheet = true } label: { Label("Ghi mới", systemImage: "plus.circle.fill") }
                    Button { ledger.lockImmediately() } label: { Image(systemName: "lock.fill") }.accessibilityLabel("Khóa sổ")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddTransactionSheet(ledger: ledger).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showShortcutGuide) {
            ShortcutAutomationGuideSheet(ledger: ledger, rawSmsPaste: $rawSmsPaste).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .confirmationDialog("Tạo bút toán đảo đối ứng cho giao dịch này?", isPresented: $confirmReversal, titleVisibility: .visible) {
            Button("Đảo bút toán đối ứng", role: .destructive) {
                if let target = entryPendingReversal { notice = ledger.reverseEntry(target) }
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Sổ cái chuẩn kế toán không xóa lịch sử gốc mà ghi một bút toán ngược dấu để hoàn lại số dư ví.")
        }
    }

    private var biometricOneWayGateCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
            Label("Sổ thu chi đang được khóa bảo mật", systemImage: "faceid")
                .font(.title3.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
            Text("Toàn bộ số dư ví và lịch sử giao dịch được ẩn mặc định. Xác thực Face ID hoặc mật mã thiết bị để đi thẳng vào sổ (tự khóa ngay khi thoát ứng dụng).")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(ledger.unlockStatus).font(.caption).foregroundStyle(.secondary)
            Button { Task { await ledger.requestBiometricUnlock() } } label: {
                Label("Mở khóa bằng Face ID", systemImage: "lock.open.fill").font(.subheadline.weight(.semibold))
            }.buttonStyle(.borderedProminent)
        }
        .appllamaCard(padding: AppllamaTokens.Space.s24)
    }

    private func walletOverviewBento(isRegular: Bool) -> some View {
        let net = ledger.totalIncomeVnd - ledger.totalExpenseVnd
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chênh lệch Thu – Chi").font(.caption).foregroundStyle(.secondary)
                    Text(Vnd(clamped: net).formattedVnd).font(.system(.title, design: .serif).weight(.bold)).appllamaTabular()
                }
                Spacer()
                Button { showAddSheet = true } label: { Label("Thêm giao dịch", systemImage: "plus") }.buttonStyle(.borderedProminent)
            }
            HStack(spacing: AppllamaTokens.Space.s16) {
                Label("Thu: \(Vnd(clamped: ledger.totalIncomeVnd).formattedVnd)", systemImage: "arrow.down.left.circle.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.positive).appllamaTabular()
                Label("Chi: \(Vnd(clamped: ledger.totalExpenseVnd).formattedVnd)", systemImage: "arrow.up.right.circle.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.danger).appllamaTabular()
            }
            Divider()
            let cols = isRegular ? Array(repeating: GridItem(.flexible(), spacing: 10), count: 4) : Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(MobileLedgerStore.walletIds, id: \.self) { wid in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(wid).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text((Vnd(canonical: ledger.wallets[wid] ?? "0") ?? Vnd(clamped: 0)).formattedVnd)
                            .font(.subheadline.weight(.semibold)).appllamaTabular()
                    }
                    .appllamaSubPanel()
                }
            }
        }
        .appllamaCard()
    }

    private var sevenDayExpenseChartCard: some View {
        let series = ledger.lastSevenDaysExpenses()
        let peak = max(1, series.map { max(0, $0.amount) }.max() ?? 1)
        let hasRefundDay = series.contains { $0.amount < 0 }
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Nhịp chi tiêu 7 ngày lịch UTC+7", systemImage: "chart.bar.xaxis")
                .font(.subheadline.weight(.semibold))
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(series, id: \.dayLabel) { pt in
                    VStack(spacing: 6) {
                        if pt.amount > 0 {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(AppllamaTokens.Semantic.accent)
                                .frame(height: max(4, CGFloat(Double(pt.amount) / Double(peak)) * 76))
                        } else {
                            Rectangle().fill(AppllamaTokens.Semantic.hairline).frame(height: 1)
                        }
                        Text(pt.dayLabel).font(.caption2).foregroundStyle(.secondary).appllamaTabular()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 102, alignment: .bottom)
            if hasRefundDay {
                Text("Ngày có hoàn chi lớn hơn chi mới được ghi nhận chi ròng âm.").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .appllamaCard()
    }

    @ViewBuilder
    private var pendingBankAlertsSection: some View {
        if !ledger.pendingAlerts.isEmpty {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
                Label("Biến động ngân hàng chờ duyệt (\(ledger.pendingAlerts.count))", systemImage: "bell.badge.fill")
                    .font(.subheadline.weight(.semibold)).appllamaTabular()
                ForEach(ledger.pendingAlerts) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.walletId) *\(item.maskedLast4) • \((Vnd(canonical: item.amountVnd) ?? Vnd(clamped: 0)).formattedVnd)")
                                .font(.subheadline.weight(.semibold)).appllamaTabular()
                            Text(item.rawSummary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button("Duyệt") { notice = ledger.confirmPendingAlert(item) }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .appllamaCard()
        }
    }

    private var budgetAndAutoBankSection: some View {
        let month = String(MobileLedgerStore.currentVietnamBookDay().prefix(7))
        let limit = Vnd(canonical: ledger.monthlyBudgetVnd[month] ?? "0")?.value ?? 0
        let summary = ledger.monthlyNetExpenseSummary(month: month)
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Label("Tự động nhận cộng/trừ tiền ngân hàng", systemImage: "bolt.horizontal.circle.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Cài Tự động") { showShortcutGuide = true }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
            Toggle("Tự động ghi thẳng vào ví khi Phím tắt iOS báo biến động", isOn: $ledger.autoPostTrustedAlerts).font(.caption)
            Divider()
            HStack {
                TextField("Ngân sách tháng \(month) (₫)", text: $budgetInput).textFieldStyle(.roundedBorder).appllamaTabular()
                Button("Lưu") {
                    let msg = ledger.saveMonthlyBudget(month: month, rawVnd: budgetInput)
                    notice = msg; if msg.hasPrefix("Đã") { budgetInput = "" }
                }.buttonStyle(.bordered)
            }
            if limit > 0 {
                let over = summary.netSpent > limit
                Text("Đã chi ròng \(month): \(Vnd(clamped: summary.netSpent).formattedVnd) / \(Vnd(clamped: limit).formattedVnd)")
                    .font(.caption.weight(.semibold)).appllamaTabular()
                ProgressView(value: min(1.0, max(0.0, Double(summary.netSpent) / Double(limit))))
                    .tint(over ? AppllamaTokens.Semantic.danger : AppllamaTokens.Semantic.accent)
                Text(over ? "Vượt hạn mức: \(Vnd(clamped: summary.netSpent - limit).formattedVnd)"
                          : "Còn lại trong hạn mức: \(Vnd(clamped: limit - summary.netSpent).formattedVnd)"
                          + (summary.crossPeriodRefund > 0 ? " • Hoàn chi kỳ trước: \(Vnd(clamped: summary.crossPeriodRefund).formattedVnd)" : ""))
                    .font(.caption2).foregroundStyle(over ? AppllamaTokens.Semantic.danger : .secondary).appllamaTabular()
            }
        }
        .appllamaCard()
    }

    private var transactionHistorySection: some View {
        let rows = searchQuery.trimmingCharacters(in: .whitespaces).isEmpty
            ? ledger.entries
            : ledger.entries.filter {
                $0.note.localizedCaseInsensitiveContains(searchQuery) ||
                $0.wallet.localizedCaseInsensitiveContains(searchQuery) ||
                $0.bookDay.contains(searchQuery)
            }
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
            Text("Sổ cái giao dịch (\(rows.count)) — Nhấn giữ dòng để đảo bút toán")
                .font(.subheadline.weight(.semibold)).appllamaTabular()
            if rows.isEmpty {
                AppllamaEmptyStateCard(icon: "tray", title: "Chưa có giao dịch khớp", detail: "Bấm Thêm giao dịch hoặc kích hoạt Phím tắt tự động nhận thông báo ngân hàng.")
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(rows.prefix(80)) { row in
                        let vnd = Vnd(canonical: row.amountVnd) ?? Vnd(clamped: 0)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.note).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text("\(row.bookDay) • Ví \(row.wallet)").font(.caption).foregroundStyle(.secondary).appllamaTabular()
                            }
                            Spacer()
                            Text(vnd.formattedVnd)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(vnd.value >= 0 ? AppllamaTokens.Semantic.positive : .primary)
                                .appllamaTabular()
                        }
                        .appllamaSubPanel()
                        .contextMenu {
                            if row.kind != "reversal" {
                                Button(role: .destructive) {
                                    entryPendingReversal = row; confirmReversal = true
                                } label: { Label("Đảo bút toán đối ứng", systemImage: "arrow.uturn.backward.circle") }
                            }
                        }
                    }
                }
            }
        }
        .appllamaCard()
    }
}
