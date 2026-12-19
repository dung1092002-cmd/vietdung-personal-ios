import Foundation
import CryptoKit

/// 100% On-Device Zero-Trust Bank Notification Parser & Balance Reconciler for iPhone & iPad.
/// Supports both +/- signed alerts AND natural-language push alerts ("thanh toán 85.000 VND", "trừ 120,000đ", "nhận 500.000 VND").
enum VcbMbAlertParserMobile {

    static func parse(_ raw: String, autoConfirm: Bool = false) -> LedgerTransactionDto? {
        let clean = raw
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let lower = clean.lowercased()

        var amount: Int64 = 0
        var isIncome = false
        var endOffset = 0

        if let signed = matchWithOffset(
            pattern: "(?:GD\\s*:\\s*)?([+\\-−])\\s*(\\d{1,3}(?:[.,]\\d{3})+|\\d{4,13})\\s*(?:VND|VNĐ|đ|d\\b)?",
            in: clean
        ), signed.groups.count >= 3 {
            amount = digitsToInt64(signed.groups[2])
            isIncome = (signed.groups[1] == "+")
            endOffset = signed.endOffset
        } else if let kw = matchWithOffset(
            pattern: "(?:thanh\\s*toán|thanh\\s*toan|trừ|tru|giảm|giam|chuyển\\s*đi|chuyển\\s*thành\\s*công|rút|chi|cộng|cong|nhận|nhan|tăng|tang|nạp)\\s*[:\\-]?\\s*(\\d{1,3}(?:[.,]\\d{3})+|\\d{4,13})\\s*(?:VND|VNĐ|đ|d\\b)",
            in: clean
        ), kw.groups.count >= 2 {
            amount = digitsToInt64(kw.groups[1])
            let matchedHead = kw.groups[0].lowercased()
            isIncome = ["cộng", "cong", "nhận", "nhan", "tăng", "tang", "nạp"].contains(where: matchedHead.contains)
            endOffset = kw.endOffset
        }

        guard amount > 0 else { return nil }

        var postBalance: Int64? = nil
        let tailStart = clean.index(clean.startIndex, offsetBy: min(clean.count, endOffset))
        let tailText = String(clean[tailStart...])
        if let balMatch = matchWithOffset(
            pattern: "(?:Số\\s*dư|So\\s*du|\\bSD)\\s*[:\\-]?\\s*(\\d{1,3}(?:[.,]\\d{3})+|\\d{4,14})",
            in: tailText
        ), balMatch.groups.count >= 2 {
            postBalance = digitsToInt64(balMatch.groups[1])
        }

        let accountKind: Int
        let sourceTag: String
        if lower.contains("vietcombank") || lower.contains("vcb") {
            accountKind = 1
            sourceTag = "vcb_auto"
        } else if lower.contains("mbbank") || lower.contains("mb bank") || lower.contains("|gd:") || lower.contains("mb ") {
            accountKind = 2
            sourceTag = "mb_auto"
        } else {
            accountKind = 1 // Default primary card/bank wallet to VCB if bank name omitted in short SMS/push
            sourceTag = "bank_auto"
        }

        let maskedAcc = extractMaskedAccount(clean)
        let note = extractCleanNote(clean)
        let category = suggestCategory(lower + " " + note.lowercased(), isIncome: isIncome)

        let isoFmt = ISO8601DateFormatter()
        let nowUtc = isoFmt.string(from: Date())
        let dayFmt = DateFormatter()
        dayFmt.dateFormat = "yyyy-MM-dd"
        let todayKey = dayFmt.string(from: Date())

        let canonical = "\(accountKind)|\(isIncome ? 1 : 0)|\(amount)|\(postBalance ?? -1)|\(redactDigits(lower))"
        let dedup = SHA256.hash(data: Data(canonical.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()

        return LedgerTransactionDto(
            Id: "bnk_\(dedup)",
            OwnerId: "owner_local",
            DateKey: todayKey,
            CreatedAtUtc: nowUtc,
            UpdatedAtUtc: nowUtc,
            Account: accountKind,
            TargetAccount: accountKind,
            Direction: isIncome ? 1 : 0,
            AmountVnd: amount,
            ReportedBalanceAfterVnd: postBalance,
            MaskedAccountNumber: maskedAcc,
            Category: category,
            Note: note,
            Source: sourceTag,
            ReferenceCode: "",
            DedupSha256: dedup,
            Status: autoConfirm ? 1 : 0,
            IsDeleted: false,
            Version: 1
        )
    }

    static func verifyDelta(prevBalance: Int64, tx: LedgerTransactionDto) -> (hasSD: Bool, exact: Bool, expected: Int64, delta: Int64) {
        let expected = tx.Direction == 1 ? (prevBalance + tx.AmountVnd) : (prevBalance - tx.AmountVnd)
        guard let reported = tx.ReportedBalanceAfterVnd else {
            return (false, true, expected, 0)
        }
        let delta = reported - expected
        return (true, delta == 0, expected, delta)
    }

    private static func extractMaskedAccount(_ text: String) -> String {
        guard let m = matchWithOffset(pattern: "(?:TK|Tài\\s*khoản|Tai\\s*khoan)\\s*(?:VCB|MB)?\\s*[:\\-]?\\s*([0-9xX*]{4,19})", in: text),
              m.groups.count >= 2 else { return "" }
        let digits = m.groups[1].filter { $0.isNumber }
        if digits.count >= 4 { return "***" + String(digits.suffix(4)) }
        return ""
    }

    private static func extractCleanNote(_ text: String) -> String {
        if let m = matchWithOffset(pattern: "(?:\\|?\\s*ND|Nội\\s*dung|Noi\\s*dung|Ref)\\s*[:\\-]\\s*(.+)$", in: text), m.groups.count >= 2 {
            return String(m.groups[1].trimmingCharacters(in: .whitespacesAndNewlines).prefix(150))
        }
        return String(redactDigits(text).prefix(130))
    }

    private static func suggestCategory(_ lower: String, isIncome: Bool) -> String {
        if isIncome {
            if lower.contains("luong") || lower.contains("lương") || lower.contains("thuong") { return "Lương & Thưởng" }
            return "Thu nhập khác"
        }
        if ["highlands", "cafe", "coffee", "grabfood", "shopeefood", "com ", "cơm", "phở", "winmart", "ăn"].contains(where: lower.contains) { return "Ăn uống" }
        if ["grab", "xanh sm", "xăng", "petrolimex", "vetc", "epass"].contains(where: lower.contains) { return "Di chuyển" }
        if ["shopee", "lazada", "tiktok", "cellphones"].contains(where: lower.contains) { return "Mua sắm" }
        if ["evn", "tiền điện", "internet", "viettel", "fpt", "thuê nhà"].contains(where: lower.contains) { return "Hóa đơn & Nhà" }
        if ["ielts", "sách", "hoc", "course"].contains(where: lower.contains) { return "Học tập" }
        return "Chi tiêu khác"
    }

    private static func redactDigits(_ s: String) -> String {
        guard let rx = try? NSRegularExpression(pattern: "\\b\\d{7,19}\\b") else { return s }
        return rx.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..<s.endIndex, in: s), withTemplate: "***REDACTED")
    }

    private static func digitsToInt64(_ raw: String) -> Int64 { Int64(raw.filter { $0.isNumber }) ?? 0 }

    private static func matchWithOffset(pattern: String, in text: String) -> (groups: [String], endOffset: Int)? {
        guard let rx = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = rx.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)) else { return nil }
        var out: [String] = []
        for i in 0..<m.numberOfRanges {
            let r = m.range(at: i)
            if r.location != NSNotFound, let sr = Range(r, in: text) { out.append(String(text[sr])) }
            else { out.append("") }
        }
        let fullEnd = Range(m.range, in: text).map { text.distance(from: text.startIndex, to: $0.upperBound) } ?? text.count
        return (out, fullEnd)
    }
}
