import Foundation

struct MobileLedgerEntry: Codable, Identifiable, Equatable {
    var id: String { entryId }
    let entryId: String
    let wallet: String
    let kind: String      // "income", "expense", "transfer_out", "transfer_in", "reversal"
    let status: String    // "posted"
    let amountVnd: String // canonical Int64 string
    let note: String
    let bookDay: String   // UTC+7 YYYY-MM-DD
    let occurredAtUtc: String
    let linkedEntryId: String?
}

struct MobilePendingAlert: Codable, Identifiable, Equatable {
    var id: String { alertId }
    let alertId: String
    let walletId: String
    let maskedLast4: String
    let amountVnd: String
    let rawSummary: String
    let occurredAtUtc: String
    let counterpartyOwn: Bool
}

struct MobileOutboxMutation: Codable, Identifiable, Equatable {
    var id: String { opId }
    let opId: String
    let entityType: String
    let entityId: String
    let baseVersion: Int64
    let operation: String
    let payloadJson: String
}

struct PersistedMobileLedger: Codable {
    var wallets: [String: String] = ["CASH": "0", "VCB": "0", "MB": "0", "OTHER": "0"]
    var entries: [MobileLedgerEntry] = []
    var pendingAlerts: [MobilePendingAlert] = []
    var outbox: [MobileOutboxMutation] = []
    var monthlyBudgetVnd: [String: String] = [:]
    var autoPostTrustedAlerts: Bool = true
    var lastSyncedRevision: Int64 = 0
    var lastSyncedUtc: String? = nil
}
