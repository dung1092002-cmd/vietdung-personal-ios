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
                // 1. Collision-Free KPI Header
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TỔNG SỐ DƯ (VCB • MB • TIỀN MẶT)")
                            .font(.caption2.bold()).foregroundColor(.secondary).lineLimit(1)
                        Text(formatVnd(totalWealth))
                            .font(.system(size: 25, weight: .bold).monospacedDigit())
                            .lineLimit(1).minimumScaleFactor(0.75)

                        HStack(spacing: 10) {
                            pillStat("VCB", appState.walletBalance(1), .green)
                            Spacer(minLength: 4)
                            pillStat("MB Bank", appState.walletBalance(2), .cyan)
                            Spacer(minLength: 4)
                            pillStat("Tiền mặt", appState.walletBalance(0), .secondary)
                        }
                        Divider()
                        HStack {
                            Text("Thu: +\(formatVnd(monthIncome))")
                                .font(.caption.bold().monospacedDigit()).foregroundColor(.green)
                                .lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 6)
                            Text("Chi: -\(formatVnd(monthExpense))")
                                .font(.caption.bold().monospacedDigit()).foregroundColor(.red)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .padding(.vertical, 4)

                    Button {
                        showVcbMbSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.shield.fill").foregroundColor(.orange)
                            Text("Tự động biến động VCB / MB")
                                .font(.subheadline.bold())
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: 4)
                            Text(appState.pendingBankAlerts.isEmpty
                                 ? (appState.vault.autoConfirmBankAlerts ? "Tự động" : "0 chờ")
                                 : "\(appState.pendingBankAlerts.count) chờ")
                                .font(.caption.bold().monospacedDigit())
                                .lineLimit(1)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Color.green.opacity(0.2))
                                .cornerRadius(8)
                                .fixedSize()
                        }
                    }
                }

                // 2. Daily Cashflow Chart
                if !dailyGroups.isEmpty {
                    Section("Xu Hướng Thu Chi Theo Ngày") {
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
                        .frame(height: 160)
                    }
                }

                // 3. Daily Grouped Ledger
                if dailyGroups.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Text("Chưa có giao dịch nào.")
                                .font(.subheadline.bold())
                            Text("Bật 'Tự động biến động VCB / MB' (chỉ cài 1 lần 15 giây) để máy tự cộng/trừ tiền mỗi khi có giao dịch!")
                                .font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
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
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(tx.Note.isEmpty ? tx.Category : tx.Note)
                                            .font(.subheadline.weight(.semibold)).lineLimit(2)
                                        Text("\(tx.accountLabel) \(tx.MaskedAccountNumber) • \(tx.Category)")
                                            .font(.caption2).foregroundColor(.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 4)
                                    let sign = tx.Direction == 1 ? "+" : (tx.Direction == 0 ? "-" : "⇄")
                                    Text(sign + formatVnd(tx.AmountVnd))
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(tx.Direction == 1 ? .green : (tx.Direction == 0 ? .red : .cyan))
                                        .lineLimit(1)
                                        .fixedSize()
                                }
                            }
                            .onDelete { offsets in
                                for idx in offsets { appState.softDeleteTransaction(id: group.items[idx].Id) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Thu Chi Tự Động")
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
            Text(label).font(.caption2).foregroundColor(.secondary).lineLimit(1)
            Text(formatVnd(val))
                .font(.caption.bold().monospacedDigit())
                .foregroundColor(color).lineLimit(1).minimumScaleFactor(0.75)
        }
    }

    private var addTxSheet: some View {
        NavigationStack {
            Form {
                Picker("Loại", selection: $newDir) {
                    Text("Chi (-)").tag(0); Text("Thu (+)").tag(1); Text("Chuyển (⇄)").tag(2)
                }.pickerStyle(.segmented)
                Picker("Tài khoản", selection: $newAcc) {
                    Text("VCB").tag(1); Text("MB Bank").tag(2); Text("Tiền mặt").tag(0)
                }
                if newDir == 2 {
                    Picker("Tài khoản nhận", selection: $newTargetAcc) {
                        Text("VCB").tag(1); Text("MB Bank").tag(2); Text("Tiền mặt").tag(0)
                    }
                }
                TextField("Số tiền VND", text: $newAmt).keyboardType(.numberPad)
                TextField("Danh mục (Ăn uống, Lương...)", text: $newCat)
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
