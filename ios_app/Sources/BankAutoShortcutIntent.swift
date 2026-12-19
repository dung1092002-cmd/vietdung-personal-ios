import AppIntents
import Foundation

extension Notification.Name {
    static let vietDungVaultUpdatedInBackground = Notification.Name("vietDungVaultUpdatedInBackground")
}

/// Shared Atomic Background Writer used by both Apple Shortcuts AppIntent (when app is closed/backgrounded)
/// and MobileAppState (when app is active) so bank debit/credit notifications auto-book immediately.
enum BankVaultBackgroundWriter {

    static var vaultUrl: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("vietdung_mobile_vault_v4.json")
    }

    private static func currentWalletBalance(_ vault: PersistedMobileVault, kind: Int) -> Int64 {
        let key = kind == 1 ? "Vcb" : (kind == 2 ? "Mb" : "Cash")
        var bal = vault.openingBalances[key] ?? 0
        for t in vault.transactions where !t.IsDeleted && t.Status == 1 {
            if t.Account == kind {
                if t.Direction == 1 { bal += t.AmountVnd } else { bal -= t.AmountVnd }
            }
            if t.Direction == 2 && t.TargetAccount == kind { bal += t.AmountVnd }
        }
        return bal
    }

    @discardableResult
    static func ingestAndAutoReconcile(rawText: String, autoConfirm: Bool) -> Int {
        var vault = PersistedMobileVault()
        if let data = try? Data(contentsOf: vaultUrl),
           let decoded = try? JSONDecoder().decode(PersistedMobileVault.self, from: data) {
            vault = decoded
        }

        var candidates: [LedgerTransactionDto] = []
        for line in rawText.components(separatedBy: .newlines) {
            if let tx = VcbMbAlertParserMobile.parse(line, autoConfirm: autoConfirm) {
                candidates.append(tx)
            }
        }
        if candidates.isEmpty, let single = VcbMbAlertParserMobile.parse(rawText, autoConfirm: autoConfirm) {
            candidates.append(single)
        }

        var added = 0
        for var tx in candidates {
            let exists = vault.transactions.contains {
                !$0.IsDeleted && !$0.DedupSha256.isEmpty && $0.DedupSha256 == tx.DedupSha256
            }
            if exists { continue }

            if autoConfirm {
                let prev = currentWalletBalance(vault, kind: tx.Account)
                let chk = VcbMbAlertParserMobile.verifyDelta(prevBalance: prev, tx: tx)
                if chk.hasSD && !chk.exact && chk.delta != 0 {
                    let nowUtc = ISO8601DateFormatter().string(from: Date())
                    vault.transactions.append(LedgerTransactionDto(
                        Id: "adj_\(UUID().uuidString.prefix(12))", OwnerId: "owner_local", DateKey: tx.DateKey,
                        CreatedAtUtc: nowUtc, UpdatedAtUtc: nowUtc, Account: tx.Account, TargetAccount: tx.Account,
                        Direction: chk.delta > 0 ? 1 : 0, AmountVnd: abs(chk.delta), ReportedBalanceAfterVnd: nil,
                        MaskedAccountNumber: tx.MaskedAccountNumber, Category: "Đối soát số dư",
                        Note: "Tự khớp số dư thực tế \(tx.accountLabel)", Source: "reconcile_auto",
                        ReferenceCode: "", DedupSha256: "", Status: 1, IsDeleted: false, Version: 1))
                }
                tx.Status = 1
            }

            vault.transactions.append(tx)
            added += 1
        }

        if added > 0 {
            vault.sequence += 1
            if let out = try? JSONEncoder().encode(vault) {
                try? out.write(to: vaultUrl, options: .atomic)
            }
        }
        return added
    }
}

/// Native iOS 16+ Background AppIntent: Appears automatically inside Apple's Shortcuts (Phím tắt) app!
/// Zero copy-paste, zero manual URL encoding, zero app-foregrounding (openAppWhenRun = false).
struct AutoRecordBankAlertIntent: AppIntent {
    static var title: LocalizedStringResource = "Tự Động Ghi Biến Động Ngân Hàng"
    static var description = IntentDescription(
        "Tự động bóc tách tin nhắn / thông báo trừ tiền, cộng tiền ngân hàng (VCB, MB...) và cập nhật thẳng vào số dư Việt Dũng ở chế độ chạy ngầm."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Nội dung thông báo ngân hàng")
    var alertText: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let added = BankVaultBackgroundWriter.ingestAndAutoReconcile(rawText: alertText, autoConfirm: true)
        await MainActor.run {
            NotificationCenter.default.post(name: .vietDungVaultUpdatedInBackground, object: nil)
        }
        return .result(value: added > 0 ? "Đã tự động ghi \(added) biến động số dư." : "Không có biến động mới.")
    }
}

struct VietDungAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AutoRecordBankAlertIntent(),
            phrases: [
                "Ghi biến động ngân hàng trong \(.applicationName)",
                "Tự động thu chi trong \(.applicationName)"
            ],
            shortTitle: "Ghi Thu Chi Tự Động",
            systemImageName: "creditcard.and.123"
        )
    }
}
