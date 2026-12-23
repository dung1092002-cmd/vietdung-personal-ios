import Foundation

struct FinanceChartDayPoint: Identifiable, Equatable {
    var id: String { dayKey }
    let dayKey: String      // yyyy-MM-dd (UTC+7)
    let shortLabel: String  // dd/MM
    let isToday: Bool
    let incomeVnd: Int64
    let expenseVnd: Int64   // net expense (can be < 0 when refund exceeds day's new expense)
    let transactionCount: Int

    var netDeltaVnd: Int64 { incomeVnd - expenseVnd }
    var hasNegativeExpenseFromRefund: Bool { expenseVnd < 0 }
}

struct FinanceChartWindowSummary: Equatable {
    let windowDays: Int
    let points: [FinanceChartDayPoint]
    let totalIncomeVnd: Int64
    let totalExpenseVnd: Int64
    let netDeltaVnd: Int64
    let savingsRatePercent: Double?     // nil when totalIncomeVnd <= 0 (zero-division safe)
    let currentMonthKey: String         // yyyy-MM (UTC+7)
    let monthNetExpenseVnd: Int64
    let monthCrossPeriodRefundVnd: Int64
    let budgetLimitVnd: Int64
    let budgetUsedPercent: Double?      // nil when budgetLimitVnd <= 0 (zero-division safe)
    let hasAnyTransactionInWindow: Bool
}

/// Pure Domain 7/30-Day Finance Accounting Engine (Vietnam UTC+7, exact integer VND, zero rounding, dedup & transfer safe).
enum FinanceChartLogic {
    private static let vnTimeZone = TimeZone(secondsFromGMT: 7 * 3600)!

    static func vietnamCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = vnTimeZone
        return cal
    }

    static func dayKey(from date: Date, calendar: Calendar = vietnamCalendar()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func shortDayLabel(_ dayKey: String) -> String {
        let parts = dayKey.split(separator: "-")
        guard parts.count == 3 else { return dayKey }
        return "\(parts[2])/\(parts[1])"
    }

    static func formatExactVnd(_ value: Int64, explicitPlus: Bool = false) -> String {
        let absFormatted = Vnd(clamped: value == .min ? .max : abs(value)).formattedVnd
        if value < 0 { return "-\(absFormatted)" }
        if explicitPlus && value > 0 { return "+\(absFormatted)" }
        return absFormatted
    }

    static func evaluate(
        entries: [MobileLedgerEntry],
        monthlyBudgets: [String: String],
        windowDays: Int,
        now: Date = Date()
    ) -> FinanceChartWindowSummary {
        let span = windowDays == 30 ? 30 : 7
        let cal = vietnamCalendar()
        let todayStart = cal.startOfDay(for: now)
        let todayKey = dayKey(from: todayStart, calendar: cal)
        let currentMonthKey = String(todayKey.prefix(7))

        let orderedKeys: [String] = (0..<span).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: todayStart) ?? todayStart
            return dayKey(from: d, calendar: cal)
        }

        var dayIncome: [String: Int64] = [:]
        var dayExpense: [String: Int64] = [:]
        var dayTxCount: [String: Int] = [:]
        let keySet = Set(orderedKeys)

        var seenIds: Set<String> = []
        var monthExpenseEntryIds: Set<String> = []
        var monthGrossExpense: Int64 = 0
        var monthRefunds: [(amount: Int64, linkedId: String?)] = []

        for row in entries {
            guard !row.entryId.isEmpty, seenIds.insert(row.entryId).inserted else { continue }
            guard row.status.lowercased() == "posted" else { continue }
            let kind = row.kind.lowercased()
            if kind == "transfer_in" || kind == "transfer_out" { continue }
            guard let parsed = Vnd(canonical: row.amountVnd), parsed.value != 0, parsed.value != .min else { continue }
            let val = parsed.value

            // Monthly budget tracking strictly scoped to currentMonthKey (yyyy-MM-01 .. todayKey) even across month rollover
            if row.bookDay.hasPrefix(currentMonthKey) && row.bookDay <= todayKey {
                if kind == "expense" && val < 0 {
                    monthGrossExpense = safeAdd(monthGrossExpense, abs(val))
                    monthExpenseEntryIds.insert(row.entryId)
                } else if kind == "reversal" && val > 0 {
                    monthRefunds.append((val, row.linkedEntryId))
                }
            }

            guard keySet.contains(row.bookDay) else { continue }
            switch kind {
            case "income" where val > 0:
                dayIncome[row.bookDay] = safeAdd(dayIncome[row.bookDay] ?? 0, val)
                dayTxCount[row.bookDay, default: 0] += 1
            case "expense" where val < 0:
                dayExpense[row.bookDay] = safeAdd(dayExpense[row.bookDay] ?? 0, abs(val))
                dayTxCount[row.bookDay, default: 0] += 1
            case "reversal":
                if val > 0 {
                    dayExpense[row.bookDay] = safeAdd(dayExpense[row.bookDay] ?? 0, -val)
                } else {
                    dayIncome[row.bookDay] = safeAdd(dayIncome[row.bookDay] ?? 0, val)
                }
                dayTxCount[row.bookDay, default: 0] += 1
            default:
                break
            }
        }

        let points: [FinanceChartDayPoint] = orderedKeys.map { k in
            FinanceChartDayPoint(
                dayKey: k,
                shortLabel: shortDayLabel(k),
                isToday: k == todayKey,
                incomeVnd: dayIncome[k] ?? 0,
                expenseVnd: dayExpense[k] ?? 0,
                transactionCount: dayTxCount[k] ?? 0
            )
        }

        let totalIncomeVnd = points.reduce(Int64(0)) { safeAdd($0, $1.incomeVnd) }
        let totalExpenseVnd = points.reduce(Int64(0)) { safeAdd($0, $1.expenseVnd) }
        let netDeltaVnd = safeAdd(totalIncomeVnd, -totalExpenseVnd)
        let savingsPct: Double? = totalIncomeVnd > 0
            ? (Double(netDeltaVnd) * 100.0 / Double(totalIncomeVnd))
            : nil

        let totalMonthRefund = monthRefunds.reduce(Int64(0)) { safeAdd($0, $1.amount) }
        let crossMonthRefund = monthRefunds
            .filter { $0.linkedId == nil || !monthExpenseEntryIds.contains($0.linkedId!) }
            .reduce(Int64(0)) { safeAdd($0, $1.amount) }
        let monthNetExp = safeAdd(monthGrossExpense, -totalMonthRefund)

        let budgetLimitVnd = Vnd(canonical: monthlyBudgets[currentMonthKey] ?? "0")?.value ?? 0
        let budgetPct: Double? = budgetLimitVnd > 0
            ? (Double(monthNetExp) * 100.0 / Double(budgetLimitVnd))
            : nil

        return FinanceChartWindowSummary(
            windowDays: span,
            points: points,
            totalIncomeVnd: totalIncomeVnd,
            totalExpenseVnd: totalExpenseVnd,
            netDeltaVnd: netDeltaVnd,
            savingsRatePercent: savingsPct,
            currentMonthKey: currentMonthKey,
            monthNetExpenseVnd: monthNetExp,
            monthCrossPeriodRefundVnd: crossMonthRefund,
            budgetLimitVnd: max(0, budgetLimitVnd),
            budgetUsedPercent: budgetPct,
            hasAnyTransactionInWindow: points.contains { $0.transactionCount > 0 }
        )
    }

    private static func safeAdd(_ a: Int64, _ b: Int64) -> Int64 {
        let (res, overflow) = a.addingReportingOverflow(b)
        if !overflow { return res }
        return b >= 0 ? .max : .min + 1
    }
}
