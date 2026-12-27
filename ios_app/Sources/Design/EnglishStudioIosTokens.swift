import SwiftUI

/// Quiet Luxury color & typography tokens for the 5-Tab English Studio on iPadOS & iOS (zero raw hex in Views).
enum EnglishStudioIosTokens {
    static let navyPrimary = Color(red: 0.082, green: 0.169, blue: 0.271)
    static let navySoft = Color(red: 0.125, green: 0.251, blue: 0.396)
    static let goldAccent = Color(red: 0.965, green: 0.737, blue: 0.286)
    static let warmBannerBg = Color(red: 1.000, green: 0.961, blue: 0.875)
    static let warmBannerBorder = Color(red: 0.953, green: 0.851, blue: 0.608)
    static let cefrBadgeBg = Color(red: 0.961, green: 0.918, blue: 0.816)
    static let cefrBadgeInk = Color(red: 0.455, green: 0.322, blue: 0.055)
    static let softSelectionBg = Color(red: 0.933, green: 0.957, blue: 0.988)
    static let highlightWordBg = Color(red: 0.992, green: 0.922, blue: 0.718)
    static let mapWaterBg = Color(red: 0.820, green: 0.918, blue: 0.988)
    static let mapWaterStroke = Color(red: 0.224, green: 0.475, blue: 0.722)
    static let mapGreenBg = Color(red: 0.835, green: 0.953, blue: 0.878)
    static let mapGreenStroke = Color(red: 0.118, green: 0.518, blue: 0.349)
    static let mapExpandedBg = Color(red: 0.992, green: 0.925, blue: 0.757)
    static let mapExpandedStroke = Color(red: 0.776, green: 0.545, blue: 0.118)
    static let mapNeutralBg = Color(red: 0.918, green: 0.937, blue: 0.961)
    static let mapNeutralStroke = Color(red: 0.388, green: 0.463, blue: 0.553)
    static let mapRoadFill = Color(red: 0.867, green: 0.890, blue: 0.918)

    static func seriesColor(_ index: Int) -> Color {
        switch index % 5 {
        case 0: return Color(red: 0.082, green: 0.282, blue: 0.478)
        case 1: return Color(red: 0.831, green: 0.627, blue: 0.141)
        case 2: return Color(red: 0.090, green: 0.478, blue: 0.361)
        case 3: return Color(red: 0.659, green: 0.282, blue: 0.408)
        default: return Color(red: 0.384, green: 0.329, blue: 0.659)
        }
    }

    static func roleChipColor(_ tag: String) -> Color {
        switch tag.uppercased() {
        case "S": return Color(red: 0.082, green: 0.282, blue: 0.478)
        case "V", "AUX": return Color(red: 0.745, green: 0.490, blue: 0.078)
        case "O", "C": return Color(red: 0.090, green: 0.478, blue: 0.361)
        default: return Color(red: 0.392, green: 0.455, blue: 0.545)
        }
    }

    static func cleanCefr(_ raw: String) -> String {
        let up = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        for code in ["A1", "A2", "B1", "B2", "C1", "C2"] where up.contains(code) {
            return code
        }
        return ""
    }

    static func shortPosVi(_ raw: String) -> String {
        let low = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if low.contains("phrase") || low.contains("idiom") { return "Cụm từ" }
        var out: [String] = []
        let parts = low.split(whereSeparator: { $0 == "," || $0 == "/" || $0 == ";" }).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        for p in (parts.isEmpty ? [low] : parts) {
            let clean = p.replacingOccurrences(of: ".", with: "")
            let vi: String
            switch clean {
            case "n", "noun": vi = "Danh từ"
            case "v", "verb": vi = "Động từ"
            case "adj", "adjective": vi = "Tính từ"
            case "adv", "adverb": vi = "Trạng từ"
            case "prep", "preposition": vi = "Giới từ"
            case "pron", "pronoun": vi = "Đại từ"
            case "conj", "conjunction": vi = "Liên từ"
            case "det", "determiner", "indefinite article", "definite article": vi = "Từ hạn định"
            case "modal", "auxiliary verb": vi = "Trợ động từ"
            default: vi = raw.isEmpty ? "Từ vựng" : raw
            }
            if !out.contains(vi) { out.append(vi) }
        }
        return out.joined(separator: ", ")
    }
}
