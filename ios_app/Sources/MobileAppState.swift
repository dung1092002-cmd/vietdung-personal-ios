import Foundation
import LocalAuthentication
import SwiftUI
import UIKit

struct PersistedMobileVault: Codable {
    var sequence: Int64 = 1
    var otaVersion: String = "4.1.0"
    var verifiedOtaHtml: String = ""
    var pcName: String = ""
    var lanBaseUrl: String = ""
    var tsBaseUrl: String = ""
    var lastSyncSummary: String = "Chưa đồng bộ 3 thiết bị"
    var openingBalances: [String: Int64] = ["Vcb": 0, "Mb": 0, "Cash": 0]
    var transactions: [LedgerTransactionDto] = []
    var masteredTerms: Set<String> = []
    var completedLessons: Set<String> = []
}

@MainActor
final class MobileAppState: ObservableObject {
    @Published var seed: StandaloneSeedRoot?
    @Published var vault = PersistedMobileVault()
    @Published var currentVocabDay: Int = 1
    @Published var requireBiometricLock: Bool = false
    @Published var isUnlocked: Bool = true
    @Published var isPcReachable: Bool = false
    @Published var toastBanner: String = ""

    let deviceRoleId: String
    let ownMailboxFileName: String
    private let vaultFileUrl: URL

    init() {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        deviceRoleId = isPad ? "ipad" : "iphone"
        ownMailboxFileName = isPad ? "ipad_mailbox.vdupk" : "iphone_mailbox.vdupk"

        let docDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        vaultFileUrl = docDir.appendingPathComponent("vietdung_mobile_vault_v4.json")

        loadLocalVault()
        loadEmbeddedSeed()
        OfflineDictionaryEngine.shared.preloadAsync()
    }

    var localShortcutToken: String { KeychainVault.getOrCreateShortcutToken() }
    var activeTransactions: [LedgerTransactionDto] {
        vault.transactions.filter { !$0.IsDeleted }.sorted { $0.DateKey == $1.DateKey ? $0.UpdatedAtUtc > $1.UpdatedAtUtc : $0.DateKey > $1.DateKey }
    }
    var pendingBankAlerts: [LedgerTransactionDto] {
        activeTransactions.filter { $0.Status == 0 }
    }

    func walletBalance(_ kind: Int) -> Int64 {
        let key = kind == 1 ? "Vcb" : (kind == 2 ? "Mb" : "Cash")
        var bal = vault.openingBalances[key] ?? 0
        for t in vault.transactions where !t.IsDeleted && t.Status == 1 {
            if t.Account == kind {
                if t.Direction == 1 { bal += t.AmountVnd }
                else { bal -= t.AmountVnd }
            }
            if t.Direction == 2 && t.TargetAccount == kind {
                bal += t.AmountVnd
            }
        }
        return bal
    }

    func unlockWithBiometrics() {
        let ctx = LAContext()
        var err: NSError?
        if ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) {
            ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Mở khóa dữ liệu tài chính VCB/MB & Học tập") { ok, _ in
                Task { @MainActor in if ok { self.isUnlocked = true } }
            }
        } else {
            isUnlocked = true
        }
    }

    func handleIncomingUrl(_ url: URL) {
        guard url.scheme?.lowercased() == "vietdung",
              url.host?.lowercased() == "bank-ingest",
              let comp = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let token = comp.queryItems?.first(where: { $0.name == "token" })?.value ?? ""
        let rawText = comp.queryItems?.first(where: { $0.name == "text" })?.value ?? ""
        guard token == localShortcutToken else {
            toastBanner = "⚠ Đã chặn URL không hợp lệ (Sai khóa bảo mật Shortcuts nội bộ)!"
            return
        }
        let count = ingestRawBankNotifications(rawText)
        if count > 0 {
            toastBanner = "⚡ Đã bắt \(count) biến động VCB/MB vào Hộp thư Chờ Xác Nhận!"
            Task { await performThreeDeviceSync() }
        }
    }

    @discardableResult
    func ingestRawBankNotifications(_ multiLine: String) -> Int {
        var added = 0
        for line in multiLine.components(separatedBy: .newlines) {
            if let tx = VcbMbAlertParserMobile.parse(line),
               !vault.transactions.contains(where: { !$0.IsDeleted && !$0.DedupSha256.isEmpty && $0.DedupSha256 == tx.DedupSha256 }) {
                vault.transactions.append(tx)
                added += 1
            }
        }
        if added == 0, let single = VcbMbAlertParserMobile.parse(multiLine),
           !vault.transactions.contains(where: { !$0.IsDeleted && $0.DedupSha256 == single.DedupSha256 }) {
            vault.transactions.append(single)
            added = 1
        }
        if added > 0 { saveLocalVault() }
        return added
    }

    func confirmPendingAlert(id: String, createAdjustment: Bool) {
        guard let idx = vault.transactions.firstIndex(where: { $0.Id == id }) else { return }
        var tx = vault.transactions[idx]
        let prev = walletBalance(tx.Account)
        let chk = VcbMbAlertParserMobile.verifyDelta(prevBalance: prev, tx: tx)

        if createAdjustment && chk.hasSD && !chk.exact && chk.delta != 0 {
            let nowUtc = ISO8601DateFormatter().string(from: Date())
            vault.transactions.append(LedgerTransactionDto(
                Id: "adj_\(UUID().uuidString.prefix(12))", OwnerId: "owner_local", DateKey: tx.DateKey,
                CreatedAtUtc: nowUtc, UpdatedAtUtc: nowUtc, Account: tx.Account, TargetAccount: tx.Account,
                Direction: chk.delta > 0 ? 1 : 0, AmountVnd: abs(chk.delta), ReportedBalanceAfterVnd: nil,
                MaskedAccountNumber: tx.MaskedAccountNumber, Category: "Đối soát số dư",
                Note: "Bút toán tự cân bằng số dư \(tx.accountLabel)", Source: "reconcile_auto",
                ReferenceCode: "", DedupSha256: "", Status: 1, IsDeleted: false, Version: 1))
        }
        tx.Status = 1
        tx.Version += 1
        tx.UpdatedAtUtc = ISO8601DateFormatter().string(from: Date())
        vault.transactions[idx] = tx
        saveLocalVault()
        Task { await performThreeDeviceSync() }
    }

    func addManualTransaction(direction: Int, account: Int, targetAccount: Int, amount: Int64, category: String, note: String) {
        let nowUtc = ISO8601DateFormatter().string(from: Date())
        let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"
        vault.transactions.append(LedgerTransactionDto(
            Id: "tx_\(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(18))",
            OwnerId: "owner_local", DateKey: fmt.string(from: Date()), CreatedAtUtc: nowUtc, UpdatedAtUtc: nowUtc,
            Account: account, TargetAccount: targetAccount, Direction: direction, AmountVnd: amount,
            ReportedBalanceAfterVnd: nil, MaskedAccountNumber: "", Category: category, Note: note,
            Source: "manual_\(deviceRoleId)", ReferenceCode: "", DedupSha256: "", Status: 1, IsDeleted: false, Version: 1))
        saveLocalVault()
        Task { await performThreeDeviceSync() }
    }

    func softDeleteTransaction(id: String) {
        guard let idx = vault.transactions.firstIndex(where: { $0.Id == id }) else { return }
        vault.transactions[idx].IsDeleted = true
        vault.transactions[idx].Status = 2
        vault.transactions[idx].UpdatedAtUtc = ISO8601DateFormatter().string(from: Date())
        saveLocalVault()
        Task { await performThreeDeviceSync() }
    }

    func toggleVocabMastered(_ term: String) {
        let key = term.lowercased()
        if vault.masteredTerms.contains(key) { vault.masteredTerms.remove(key) } else { vault.masteredTerms.insert(key) }
        saveLocalVault()
    }

    func toggleLessonCompleted(_ id: String) {
        if vault.completedLessons.contains(id) { vault.completedLessons.remove(id) } else { vault.completedLessons.insert(id) }
        saveLocalVault()
    }

    private func loadEmbeddedSeed() {
        guard let url = Bundle.main.url(forResource: "standalone_seed", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(StandaloneSeedRoot.self, from: data) else { return }
        seed = decoded
    }

    func saveLocalVault() {
        if let data = try? JSONEncoder().encode(vault) { try? data.write(to: vaultFileUrl, options: .atomic) }
    }

    private func loadLocalVault() {
        if let data = try? Data(contentsOf: vaultFileUrl),
           let decoded = try? JSONDecoder().decode(PersistedMobileVault.self, from: data) { vault = decoded }
    }
}
