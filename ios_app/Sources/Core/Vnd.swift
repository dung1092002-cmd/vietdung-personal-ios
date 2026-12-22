import Foundation

/// Exact Int64 Vietnamese Dong type (CONST-13: zero floating point money, Int64.min-safe negation).
struct Vnd: Codable, Equatable, Hashable {
    let value: Int64

    init?(canonical raw: String) {
        guard !raw.isEmpty,
              raw.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || $0 == 45 }),
              let amount = Int64(raw),
              String(amount) == raw else {
            return nil
        }
        self.value = amount
    }

    init?(positive raw: String) {
        let cleaned = raw.replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Vnd(canonical: cleaned), parsed.value > 0 else { return nil }
        self = parsed
    }

    init(clamped amount: Int64) {
        self.value = amount
    }

    func negated() -> Vnd? {
        guard value != .min else { return nil }
        return Vnd(clamped: -value)
    }

    var wireString: String { String(value) }

    var formattedVnd: String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        let rendered = formatter.string(from: NSNumber(value: value)) ?? String(value)
        return "\(rendered) ₫"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = Vnd(canonical: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Số tiền không hợp lệ")
        }
        self = parsed
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(String(value))
    }
}

/// Parses real Vietnamese bank balance notifications (VCB, MB, TCB, BIDV, ACB, VietinBank, TPBank, VPBank)
/// delivered automatically via iOS Shortcuts Automation (`vietdung://bank-alert?text=...`).
enum BankNotificationParser {
    struct ParsedAlert: Equatable {
        let walletId: String
        let accountLast4: String
        let signedAmount: Int64
        let summary: String
    }

    static func parse(rawText: String, fallbackBank: String = "VCB") -> ParsedAlert? {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let upper = text.uppercased()

        let wallet: String
        if upper.contains("VCB") || upper.contains("VIETCOMBANK") {
            wallet = "VCB"
        } else if upper.contains("MBBANK") || upper.contains("MB ") || upper.contains("TK MB") {
            wallet = "MB"
        } else if ["TCB", "TECHCOMBANK", "BIDV", "ACB", "VIETIN", "CTG", "TPB", "VPB"].contains(where: upper.contains) {
            wallet = "OTHER"
        } else {
            wallet = ["CASH", "VCB", "MB", "OTHER"].contains(fallbackBank) ? fallbackBank : "VCB"
        }

        // Match signed amount like +2,500,000VND, -65.000 VND, -120,000đ
        let amountPattern = #"([+\-])\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]{4,12})\s*(?:VND|VNĐ|Đ|D\b)?"#
        guard let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let signRange = Range(match.range(at: 1), in: text),
              let digitsRange = Range(match.range(at: 2), in: text) else {
            return nil
        }

        let signChar = String(text[signRange])
        let cleanDigits = text[digitsRange].filter(\.isNumber)
        guard let magnitude = Int64(cleanDigits), magnitude > 0 else { return nil }
        let signed = signChar == "-" ? -magnitude : magnitude

        // Match masked or full account digits near TK / STK
        var last4 = "0000"
        let accPattern = #"(?:TK|STK|ACCOUNT)[^\d]*([0-9xX*]{4,16})"#
        if let accRe = try? NSRegularExpression(pattern: accPattern, options: [.caseInsensitive]),
           let accMatch = accRe.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r = Range(accMatch.range(at: 1), in: text) {
            let tailDigits = text[r].filter(\.isNumber)
            if !tailDigits.isEmpty {
                last4 = String(tailDigits.suffix(4)).padding(toLength: 4, withPad: "0", startingAt: 0)
            }
        }

        return ParsedAlert(walletId: wallet, accountLast4: last4, signedAmount: signed, summary: String(text.prefix(140)))
    }
}

#if QA_WIRE
let qaInput = FileHandle.standardInput.readDataToEndOfFile()
let qaAmount = try JSONDecoder().decode(Vnd.self, from: qaInput)
FileHandle.standardOutput.write(try JSONEncoder().encode(qaAmount))
#endif
