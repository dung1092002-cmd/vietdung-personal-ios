import Charts
import SwiftUI

struct FinanceAndTrendMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @State private var showAddSheet = false
    @State private var showVcbMbSheet = false

    @State private var newDir: Int = 0
    @State private var newAcc: Int = 1
    @State private var newTargetAcc: Int = 2
    @State private var newAmt: String = ""
    @State private var newCat: String = "Ăn uống"
    @State private var newNote: String = ""

    private var monthPrefix: String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM"
        return f.string(from: Date())
    }

    private var confirmedMonthTx: [LedgerTransactionDto] {
        appState.activeTransactions.filter { $0.Status == 1 && $0.DateKey.hasPrefix(monthPrefix) }
    }

    private var monthIncome: Int64 {
        confirmedMonthTx.filter { $0.Direction == 1 }.reduce(0) { $0 + $1.AmountVnd }
    }

    private var monthExpense: Int64 {
        confirmedMonthTx.filter { $0.Direction == 0 }.reduce(0) { $0 + $1.AmountVnd }
    }

    private var totalWealth: Int64 {
        appState.walletBalance(1) + appState.walletBalance(2) + appState.walletBalance(0)
    }

    private var dailyGroups: [(dateKey: String, net: Int64, items: [LedgerTransactionDto])] {
        let grouped = Dictionary(grouping: appState.activeTransactions, by: { $0.DateKey })
        return grouped.keys.sorted(by: >).map { key in
            let list = grouped[key] ?? []
            let inc = list.filter { $0.Status == 1 && $0.Direction == 1 }.reduce(0) { $0 + $1.AmountVnd }
            let exp = list.filter { $0.Status == 1 && $0.Direction == 0 }.reduce(0) { $0 + $1.AmountVnd }
            return (key, inc - exp, list)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Quiet Luxury Asset & Cashflow KPI Section
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TỔNG TÀI SẢN RÒNG (VCB + MB + TIỀN MẶT)")
                            .font(.caption2.bold()).foregroundColor(.secondary)
                        Text(formatVnd(totalWealth))
                            .font(.system(size: 26, weight: .bold).monospacedDigit())
                        HStack(spacing: 12) {
                            pillStat("VCB", appState.walletBalance(1), .green)
                            pillStat("MB Bank", appState.walletBalance(2), .cyan)
                            pillStat("Tiền mặt", appState.walletBalance(0), .secondary)
                        }
                        Divider()
                        HStack {
                            Text("Thu tháng: +\(formatVnd(monthIncome))").font(.caption.bold().monospacedDigit()).foregroundColor(.green)
                            Spacer()
                            Text("Chi tháng: -\(formatVnd(monthExpense))").font(.caption.bold().monospacedDigit()).foregroundColor(.red)
                        }
                    }
                    .padding(.vertical, 4)

                    Button {
                        showVcbMbSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.shield.fill").foregroundColor(.orange)
                            Text("Xác nhận & Đối soát biến động VCB / MB")
                                .font(.subheadline.bold())
                            Spacer()
                            Text("\(appState.pendingBankAlerts.count) chờ")
                                .font(.caption.bold().monospacedDigit())
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(appState.pendingBankAlerts.isEmpty ? Color.secondary.opacity(0.2) : Color.orange.opacity(0.25))
                                .cornerRadius(8)
                        }
                    }
                }

                // 2. Financial Trend Chart (Daily Cashflow Bars)
                if !dailyGroups.isEmpty {
                    Section("Biểu Đồ Xu Hướng Dùng Tiền Theo Ngày") {
                        Chart {
                            ForEach(dailyGroups.prefix(14).reversed(), id: \.dateKey) { g in
                                let inc = g.items.filter { $0.Status == 1 && $0.Direction == 1 }.reduce(0) { $0 + $1.AmountVnd }
                                let exp = g.items.filter { $0.Status == 1 && $0.Direction == 0 }.reduce(0) { $0 + $1.AmountVnd }
                                BarMark(x: .value("Ngày", String(g.dateKey.suffix(5))), y: .value("Chi", exp))
                                    .foregroundStyle(.red)
                                if inc > 0 {
                                    PointMark(x: .value("Ngày", String(g.dateKey.suffix(5))), y: .value("Thu", inc))
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                        .frame(height: 165)
                    }
                }

                // 3. Daily Grouped Ledger
                if dailyGroups.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Text("Chưa có giao dịch thu chi nào.")
                                .font(.subheadline.bold())
                            Text("Bấm '+' để ghi thu chi hoặc mở 'Xác nhận biến động VCB / MB' để tự động bóc tách thông báo ngân hàng!")
                                .font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 18)
                    }
                } else {
                    ForEach(dailyGroups, id: \.dateKey) { group in
                        Section(header: HStack {
                            Text("Ngày \(group.dateKey)").font(.caption.bold().monospacedDigit())
                            Spacer()
                            Text((group.net >= 0 ? "+" : "") + formatVnd(group.net))
                                .font(.caption.bold().monospacedDigit())
                                .foregroundColor(group.net >= 0 ? .green : .secondary)
                        }) {
                            ForEach(group.items) { tx in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(tx.Note.isEmpty ? tx.Category : tx.Note)
                                            .font(.subheadline.weight(.semibold)).lineLimit(2)
                                        Text("\(tx.accountLabel) \(tx.MaskedAccountNumber) • \(tx.Category) • \(tx.Status == 1 ? "✓ Đã khớp" : "⏳ Chờ duyệt")")
                                            .font(.caption2).foregroundColor(tx.Status == 1 ? .secondary : .orange)
                                    }
                                    Spacer()
                                    let sign = tx.Direction == 1 ? "+" : (tx.Direction == 0 ? "-" : "⇄")
                                    Text(sign + formatVnd(tx.AmountVnd))
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(tx.Direction == 1 ? .green : (tx.Direction == 0 ? .red : .cyan))
                                }
                            }
                            .onDelete { offsets in
                                for idx in offsets { appState.softDeleteTransaction(id: group.items[idx].Id) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Tài Chính & Thu Chi Ngày")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $showAddSheet) { addTxSheet }
            .sheet(isPresented: $showVcbMbSheet) { VcbMbConfirmAndShortcutSheet() }
        }
    }

    private func pillStat(_ label: String, _ val: Int64, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.secondary)
            Text(formatVnd(val)).font(.caption.bold().monospacedDigit()).foregroundColor(color).lineLimit(1)
        }
    }

    private var addTxSheet: some View {
        NavigationStack {
            Form {
                Picker("Loại", selection: $newDir) {
                    Text("Chi (-)").tag(0); Text("Thu (+)").tag(1); Text("Chuyển nội bộ (⇄)").tag(2)
                }.pickerStyle(.segmented)
                Picker("Tài khoản", selection: $newAcc) {
                    Text("Vietcombank (VCB)").tag(1); Text("MB Bank").tag(2); Text("Tiền mặt").tag(0)
                }
                if newDir == 2 {
                    Picker("Sang tài khoản", selection: $newTargetAcc) {
                        Text("Vietcombank (VCB)").tag(1); Text("MB Bank").tag(2); Text("Tiền mặt").tag(0)
                    }
                }
                TextField("Số tiền VND", text: $newAmt).keyboardType(.numberPad)
                TextField("Danh mục (VD: Ăn uống, Lương...)", text: $newCat)
                TextField("Ghi chú", text: $newNote)
            }
            .navigationTitle("Ghi Thu Chi")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { showAddSheet = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        if let amt = Int64(newAmt.filter { $0.isNumber }), amt > 0 {
                            appState.addManualTransaction(direction: newDir, account: newAcc, targetAccount: newTargetAcc, amount: amt, category: newCat, note: newNote)
                            newAmt = ""; newNote = ""; showAddSheet = false
                        }
                    }
                }
            }
        }
    }
}

func formatVnd(_ value: Int64) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = "."
    return (f.string(from: NSNumber(value: value)) ?? "\(value)") + " đ"
}
