import Foundation
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

@MainActor
final class MobileLedgerStore: ObservableObject {
    static let walletIds = ["CASH", "VCB", "MB", "OTHER"]

    @Published private(set) var isUnlocked: Bool = false
    @Published private(set) var unlockStatus: String = "Sổ thu chi đang khóa bảo mật bằng Face ID."
    @Published private(set) var wallets: [String: String] = ["CASH": "0", "VCB": "0", "MB": "0", "OTHER": "0"]
    @Published private(set) var entries: [MobileLedgerEntry] = []
    @Published private(set) var pendingAlerts: [MobilePendingAlert] = []
    @Published private(set) var outbox: [MobileOutboxMutation] = []
    @Published private(set) var monthlyBudgetVnd: [String: String] = [:]
    @Published var autoPostTrustedAlerts: Bool = true { didSet { persist() } }
    @Published var lastSyncedRevision: Int64 = 0
    @Published var lastSyncedUtc: String?
    @Published private(set) var latestWebhookBanner: String = ""

    private let storeURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("VietDung2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storeURL = dir.appendingPathComponent("ledger-local.json")
        load()
    }

    static func currentVietnamBookDay(_ date: Date = Date()) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    func lockImmediately() {
        isUnlocked = false
        unlockStatus = "Đã khóa sổ bảo mật."
        AppllamaHaptics.selection()
    }

    func requestBiometricUnlock() async {
        #if canImport(LocalAuthentication)
        let ctx = LAContext()
        var err: NSError?
        if ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) {
            do {
                let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthentication,
                                                      localizedReason: "Mở khóa Sổ thu chi cá nhân Việt Dũng")
                isUnlocked = ok
                unlockStatus = ok ? "Đã xác thực sinh trắc học." : "Chưa xác thực."
                if ok { AppllamaHaptics.success() }
                return
            } catch {
                isUnlocked = false
                unlockStatus = "Đã hủy mở khóa."
                return
            }
        }
        #endif
        isUnlocked = true
        unlockStatus = "Đã mở khóa phiên trên thiết bị."
        AppllamaHaptics.success()
    }

    var totalIncomeVnd: Int64 {
        let inc = entries.filter { $0.kind == "income" }.compactMap { Vnd(canonical: $0.amountVnd)?.value }.reduce(0, +)
        let revNeg = entries.filter { $0.kind == "reversal" }.compactMap { Vnd(canonical: $0.amountVnd)?.value }.filter { $0 < 0 }.reduce(0, +)
        return max(0, inc + revNeg)
    }

    var totalExpenseVnd: Int64 {
        let exp = entries.filter { $0.kind == "expense" }.compactMap { Vnd(canonical: $0.amountVnd)?.value }.map { abs($0) }.reduce(0, +)
        let revPos = entries.filter { $0.kind == "reversal" }.compactMap { Vnd(canonical: $0.amountVnd)?.value }.filter { $0 > 0 }.reduce(0, +)
        return max(0, exp - revPos)
    }

    func lastSevenDaysExpenses() -> [(dayLabel: String, amount: Int64)] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        let now = Date()
        return (0..<7).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: now) ?? now
            let key = Self.currentVietnamBookDay(d)
            let exp = entries.filter { $0.bookDay == key && $0.kind == "expense" }
                .compactMap { Vnd(canonical: $0.amountVnd)?.value }.map { abs($0) }.reduce(0, +)
            let refund = entries.filter { $0.bookDay == key && $0.kind == "reversal" }
                .compactMap { Vnd(canonical: $0.amountVnd)?.value }.filter { $0 > 0 }.reduce(0, +)
            return (String(key.suffix(5)), exp - refund)
        }
    }

    func monthlyNetExpenseSummary(month: String) -> (netSpent: Int64, crossPeriodRefund: Int64) {
        let today = Self.currentVietnamBookDay()
        let inWindow = entries.filter { $0.status == "posted" && $0.bookDay.hasPrefix(month) && $0.bookDay <= today }
        let monthExpenseIds = Set(inWindow.filter { $0.kind == "expense" }.map(\.entryId))
        let exp = inWindow.filter { $0.kind == "expense" }.compactMap { Vnd(canonical: $0.amountVnd)?.value }.map { abs($0) }.reduce(0, +)
        var refund: Int64 = 0; var cross: Int64 = 0
        for r in inWindow where r.kind == "reversal" {
            if let val = Vnd(canonical: r.amountVnd)?.value, val > 0 {
                refund += val
                if r.linkedEntryId == nil || !monthExpenseIds.contains(r.linkedEntryId!) { cross += val }
            }
        }
        return (exp - refund, cross)
    }

    @discardableResult
    func recordEntry(wallet: String, isExpense: Bool, rawAmount: String, note: String = "", bypassLock: Bool = false) -> String {
        guard isUnlocked || bypassLock else { return "Cần mở khóa sổ trước khi ghi." }
        guard Self.walletIds.contains(wallet), let pos = Vnd(positive: rawAmount),
              let signed = isExpense ? pos.negated() : pos else { return "Nhập số tiền nguyên dương hợp lệ." }
        let (next, overflow) = (Vnd(canonical: wallets[wallet] ?? "0")?.value ?? 0).addingReportingOverflow(signed.value)
        guard !overflow else { return "Số dư ví vượt phạm vi an toàn." }
        let now = Date(); let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = MobileLedgerEntry(
            entryId: id, wallet: wallet, kind: isExpense ? "expense" : "income", status: "posted",
            amountVnd: signed.wireString, note: cleanNote.isEmpty ? (isExpense ? "Chi tiêu hằng ngày" : "Khoản thu mới") : cleanNote,
            bookDay: Self.currentVietnamBookDay(now), occurredAtUtc: ISO8601DateFormatter().string(from: now), linkedEntryId: nil)
        wallets[wallet] = String(next); entries.insert(entry, at: 0)
        stageMutation(entityType: "ledger_entry", entityId: id, operation: "create", payload: entry)
        persist(); AppllamaHaptics.success()
        return "Đã ghi vào ví \(wallet): \(signed.formattedVnd)"
    }

    func reverseEntry(_ target: MobileLedgerEntry) -> String {
        guard isUnlocked, target.kind != "reversal",
              let orig = Vnd(canonical: target.amountVnd), let rev = orig.negated() else { return "Không thể đảo bút toán này." }
        let (next, overflow) = (Vnd(canonical: wallets[target.wallet] ?? "0")?.value ?? 0).addingReportingOverflow(rev.value)
        guard !overflow else { return "Không thể đảo do tràn số dư." }
        let now = Date(); let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let revEntry = MobileLedgerEntry(
            entryId: id, wallet: target.wallet, kind: "reversal", status: "posted",
            amountVnd: rev.wireString, note: "Đảo bút toán #\(target.entryId.prefix(6))",
            bookDay: Self.currentVietnamBookDay(now), occurredAtUtc: ISO8601DateFormatter().string(from: now), linkedEntryId: target.entryId)
        wallets[target.wallet] = String(next); entries.insert(revEntry, at: 0)
        stageMutation(entityType: "ledger_reversal", entityId: id, operation: "create", payload: revEntry)
        persist(); AppllamaHaptics.warning()
        return "Đã tạo bút toán đảo đối ứng an toàn."
    }

    func transferBetweenWallets(from: String, to: String, rawAmount: String) -> String {
        guard isUnlocked, from != to, Self.walletIds.contains(from), Self.walletIds.contains(to),
              let pos = Vnd(positive: rawAmount), let neg = pos.negated() else { return "Chọn hai ví khác nhau và nhập số tiền dương." }
        let (nextFrom, ov1) = (Vnd(canonical: wallets[from] ?? "0")?.value ?? 0).addingReportingOverflow(neg.value)
        let (nextTo, ov2) = (Vnd(canonical: wallets[to] ?? "0")?.value ?? 0).addingReportingOverflow(pos.value)
        guard !ov1, !ov2 else { return "Số dư vượt giới hạn an toàn." }
        let now = Date(); let iso = ISO8601DateFormatter().string(from: now); let day = Self.currentVietnamBookDay(now)
        let gid = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let outLeg = MobileLedgerEntry(entryId: gid + "-out", wallet: from, kind: "transfer_out", status: "posted", amountVnd: neg.wireString, note: "Chuyển sang \(to)", bookDay: day, occurredAtUtc: iso, linkedEntryId: gid + "-in")
        let inLeg = MobileLedgerEntry(entryId: gid + "-in", wallet: to, kind: "transfer_in", status: "posted", amountVnd: pos.wireString, note: "Nhận từ \(from)", bookDay: day, occurredAtUtc: iso, linkedEntryId: gid + "-out")
        wallets[from] = String(nextFrom); wallets[to] = String(nextTo)
        entries.insert(inLeg, at: 0); entries.insert(outLeg, at: 0)
        stageMutation(entityType: "wallet_transfer", entityId: gid, operation: "create", payload: [outLeg, inLeg])
        persist(); AppllamaHaptics.success()
        return "Đã chuyển \(pos.formattedVnd) từ \(from) sang \(to)."
    }

    func handleIncomingWebhookUrl(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "vietdung",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return false }
        let q = Dictionary(uniqueKeysWithValues: (comps.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") })
        if let rawText = q["text"], !rawText.isEmpty, let parsed = BankNotificationParser.parse(rawText: rawText, fallbackBank: q["bank"] ?? "VCB") {
            applyParsedBankNotification(parsed); return true
        }
        if let delta = q["delta"], let v = Vnd(canonical: delta), v.value != 0 {
            let bank = Self.walletIds.contains((q["bank"] ?? "VCB").uppercased()) ? (q["bank"] ?? "VCB").uppercased() : "VCB"
            applyParsedBankNotification(.init(walletId: bank, accountLast4: String((q["account"] ?? "0000").suffix(4)), signedAmount: v.value, summary: "Tự động từ Phím tắt iOS"))
            return true
        }
        return false
    }

    func ingestRawNotificationText(_ raw: String) -> String {
        guard let parsed = BankNotificationParser.parse(rawText: raw) else { return "Không nhận diện được số tiền cộng/trừ." }
        applyParsedBankNotification(parsed); return latestWebhookBanner
    }

    private func applyParsedBankNotification(_ parsed: BankNotificationParser.ParsedAlert) {
        if autoPostTrustedAlerts {
            let msg = recordEntry(wallet: parsed.walletId, isExpense: parsed.signedAmount < 0, rawAmount: String(abs(parsed.signedAmount)), note: "Tự động NH *\(parsed.accountLast4): \(parsed.summary)", bypassLock: true)
            latestWebhookBanner = "Tự động cập nhật ngân hàng: \(msg)"
        } else {
            pendingAlerts.insert(MobilePendingAlert(alertId: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), walletId: parsed.walletId, maskedLast4: parsed.accountLast4, amountVnd: String(parsed.signedAmount), rawSummary: parsed.summary, occurredAtUtc: ISO8601DateFormatter().string(from: Date()), counterpartyOwn: false), at: 0)
            persist(); latestWebhookBanner = "Đã nhận thông báo \(parsed.walletId) *\(parsed.accountLast4) vào hàng chờ."
        }
    }

    func confirmPendingAlert(_ alert: MobilePendingAlert) -> String {
        guard isUnlocked, let v = Vnd(canonical: alert.amountVnd) else { return "Cần mở khóa sổ." }
        pendingAlerts.removeAll { $0.alertId == alert.alertId }
        return recordEntry(wallet: alert.walletId, isExpense: v.value < 0, rawAmount: String(abs(v.value)), note: alert.rawSummary)
    }

    func saveMonthlyBudget(month: String, rawVnd: String) -> String {
        guard let pos = Vnd(positive: rawVnd) else { return "Nhập ngân sách nguyên dương." }
        monthlyBudgetVnd[month] = pos.wireString; persist(); AppllamaHaptics.success()
        return "Đã lưu hạn mức tháng \(month): \(pos.formattedVnd)"
    }

    func exportSnapshot() -> PersistedMobileLedger {
        PersistedMobileLedger(wallets: wallets, entries: entries, pendingAlerts: pendingAlerts, outbox: outbox, monthlyBudgetVnd: monthlyBudgetVnd, autoPostTrustedAlerts: autoPostTrustedAlerts, lastSyncedRevision: lastSyncedRevision, lastSyncedUtc: lastSyncedUtc)
    }

    func mergeSnapshot(_ remote: PersistedMobileLedger) {
        let existingIds = Set(entries.map(\.entryId))
        let newEntries = remote.entries.filter { !existingIds.contains($0.entryId) }
        if !newEntries.isEmpty {
            entries = (entries + newEntries).sorted { $0.occurredAtUtc > $1.occurredAtUtc }
            var sums: [String: Int64] = ["CASH": 0, "VCB": 0, "MB": 0, "OTHER": 0]
            for e in entries { if let v = Vnd(canonical: e.amountVnd)?.value { sums[e.wallet, default: 0] += v } }
            for (k, v) in sums { wallets[k] = String(v) }
        }
        for (m, b) in remote.monthlyBudgetVnd where monthlyBudgetVnd[m] == nil { monthlyBudgetVnd[m] = b }
        lastSyncedRevision = max(lastSyncedRevision, remote.lastSyncedRevision)
        lastSyncedUtc = ISO8601DateFormatter().string(from: Date()); persist()
    }

    func applyRemoteSnapshot(wallets remoteWallets: [String: String], revision: Int64) {
        for (k, v) in remoteWallets where Vnd(canonical: v) != nil { wallets[k] = v }
        lastSyncedRevision = max(lastSyncedRevision, revision); lastSyncedUtc = ISO8601DateFormatter().string(from: Date()); persist()
    }

    func clearAcknowledgedOutbox(_ opIds: Set<String>) { outbox.removeAll { opIds.contains($0.opId) }; persist() }

    private func stageMutation<T: Encodable>(entityType: String, entityId: String, operation: String, payload: T) {
        let json = (try? JSONEncoder().encode(payload)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        outbox.append(MobileOutboxMutation(opId: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), entityType: entityType, entityId: entityId, baseVersion: lastSyncedRevision, operation: operation, payloadJson: json))
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL), let s = try? JSONDecoder().decode(PersistedMobileLedger.self, from: data) else { return }
        wallets = s.wallets; entries = s.entries; pendingAlerts = s.pendingAlerts; outbox = s.outbox
        monthlyBudgetVnd = s.monthlyBudgetVnd; autoPostTrustedAlerts = s.autoPostTrustedAlerts
        lastSyncedRevision = s.lastSyncedRevision; lastSyncedUtc = s.lastSyncedUtc
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(exportSnapshot()) { try? data.write(to: storeURL, options: .atomic) }
    }
}
