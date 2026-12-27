import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum IOSEnglishTextRole {
    case heroWord
    case sectionTitle
    case cardTitle
    case body
    case ipa
    case subbody
    case meta
}

/// Single shared, persistent Aa font size store (16, 18, 20, 22px) across all 5 English tabs & Sidebar Dictionary.
@MainActor
final class IOSEnglishFontScaleStore: ObservableObject {
    static let shared = IOSEnglishFontScaleStore()
    static let storageKey = "vd2.english.lectureFontPx"
    static let validLevels: [Int] = [16, 18, 20, 22]
    static let defaultPx: Int = 18

    @Published var basePx: Int {
        didSet {
            let clamped = Self.validLevels.contains(basePx) ? basePx : Self.defaultPx
            if basePx != clamped { basePx = clamped; return }
            UserDefaults.standard.set(basePx, forKey: Self.storageKey)
        }
    }

    init(userDefaults: UserDefaults = .standard) {
        let raw = userDefaults.integer(forKey: Self.storageKey)
        self.basePx = Self.validLevels.contains(raw) ? raw : Self.defaultPx
    }

    func resetToDefault() {
        basePx = Self.defaultPx
    }

    func pointSize(for role: IOSEnglishTextRole) -> CGFloat {
        let b = CGFloat(basePx)
        let raw: CGFloat
        switch role {
        case .heroWord:     raw = b + 8.0   // 24, 26, 28, 30
        case .sectionTitle: raw = b + 3.0   // 19, 21, 23, 25
        case .cardTitle:    raw = b + 1.0   // 17, 19, 21, 23
        case .body:         raw = b         // 16, 18, 20, 22
        case .ipa:          raw = b - 1.0   // 15, 17, 19, 21
        case .subbody:      raw = b - 2.0   // 14, 16, 18, 20
        case .meta:         raw = max(12.5, b - 3.5) // 12.5, 14.5, 16.5, 18.5
        }
        #if canImport(UIKit)
        // Gentle Dynamic Type integration without double-multiplying user's Aa multiplier
        let dynRatio = min(1.16, max(0.94, UIFontMetrics.default.scaledValue(for: 16.0) / 16.0))
        return (raw * dynRatio * 2.0).rounded() / 2.0
        #else
        return raw
        #endif
    }

    func font(_ role: IOSEnglishTextRole, weight: Font.Weight = .regular, italic: Bool = false, monospaced: Bool = false) -> Font {
        let sz = pointSize(for: role)
        var f: Font = monospaced ? .system(size: sz, weight: weight, design: .monospaced) : .system(size: sz, weight: weight)
        if italic { f = f.italic() }
        return f
    }
}

/// Role-paired Light & Dark adaptive tokens for the 5-Tab English Studio (WCAG >= 4.5:1 normal text, zero raw hex in Views).
enum EnglishStudioIosTokens {
    private static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { trait in
            let c = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0 / 255.0, green: c.1 / 255.0, blue: c.2 / 255.0, alpha: 1.0)
        })
        #else
        return Color(red: light.0 / 255.0, green: light.1 / 255.0, blue: light.2 / 255.0)
        #endif
    }

    // 1. Separated Text Inks (bright on dark cards, deep navy on light cards — never dark navy on dark cards!)
    static let titleInk       = adaptive(light: (18, 40, 66), dark: (243, 247, 252))
    static let bodyInk        = adaptive(light: (30, 48, 70), dark: (226, 232, 240))
    static let mutedInk       = adaptive(light: (71, 91, 112), dark: (170, 185, 204))
    static let activeTabInk   = adaptive(light: (18, 40, 66), dark: (248, 203, 102))

    // 2. Active Pill / Primary Button Pair & Gold CTA Pair (dark navy ink on gold — never white text on gold!)
    static let primaryPillBg  = adaptive(light: (21, 43, 69), dark: (246, 188, 73))
    static let primaryPillInk = adaptive(light: (255, 255, 255), dark: (16, 34, 56))
    static let goldAccent     = Color(red: 246.0 / 255.0, green: 188.0 / 255.0, blue: 73.0 / 255.0)
    static let goldCtaInk     = Color(red: 16.0 / 255.0, green: 34.0 / 255.0, blue: 56.0 / 255.0)
    static let navyHeroSurface = Color(red: 21.0 / 255.0, green: 43.0 / 255.0, blue: 69.0 / 255.0)

    // 3. Selected Row Pair (Dictionary hit, Topic row, Quiz option — dark elevated surface + gold border in Dark Mode!)
    static let selectedRowBg     = adaptive(light: (235, 243, 252), dark: (29, 46, 71))
    static let selectedRowBorder = adaptive(light: (29, 95, 167), dark: (246, 188, 73))
    static let selectedRowInk    = adaptive(light: (16, 38, 63), dark: (248, 250, 252))

    // 4. Warm Goal / Callout Banner Pair & CEFR / Status Badge Pair
    static let warmBannerBg     = adaptive(light: (255, 245, 223), dark: (39, 33, 20))
    static let warmBannerBorder = adaptive(light: (229, 196, 114), dark: (204, 160, 59))
    static let warmBannerInk    = adaptive(light: (21, 43, 69), dark: (248, 250, 252))
    static let cefrBadgeBg      = adaptive(light: (248, 232, 192), dark: (56, 44, 20))
    static let cefrBadgeInk     = adaptive(light: (94, 62, 4), dark: (252, 213, 119))

    // 5. Search & Input Field Pair + Table Header Pair
    static let inputFieldBg     = adaptive(light: (255, 255, 255), dark: (24, 34, 52))
    static let inputFieldBorder = adaptive(light: (178, 195, 214), dark: (68, 92, 126))
    static let tableHeaderBg    = adaptive(light: (21, 43, 69), dark: (34, 56, 86))

    // 6. Task 1 Map & Chart Adaptive Palette
    static let chartAxisInk      = adaptive(light: (64, 82, 104), dark: (186, 201, 219))
    static let mapWaterBg        = adaptive(light: (209, 234, 252), dark: (22, 58, 94))
    static let mapWaterStroke    = adaptive(light: (44, 108, 176), dark: (96, 175, 250))
    static let mapGreenBg        = adaptive(light: (213, 243, 224), dark: (20, 62, 44))
    static let mapGreenStroke    = adaptive(light: (26, 124, 82), dark: (74, 222, 148))
    static let mapExpandedBg     = adaptive(light: (253, 236, 193), dark: (68, 50, 18))
    static let mapExpandedStroke = adaptive(light: (186, 128, 22), dark: (250, 196, 76))
    static let mapNeutralBg      = adaptive(light: (234, 239, 245), dark: (36, 49, 68))
    static let mapNeutralStroke  = adaptive(light: (92, 112, 136), dark: (138, 158, 184))
    static let mapRoadFill       = adaptive(light: (216, 224, 233), dark: (52, 68, 92))

    static func seriesColor(_ index: Int) -> Color {
        switch index % 5 {
        case 0: return adaptive(light: (21, 72, 122), dark: (96, 165, 250))
        case 1: return adaptive(light: (196, 140, 22), dark: (246, 196, 78))
        case 2: return adaptive(light: (23, 122, 92), dark: (52, 211, 153))
        case 3: return adaptive(light: (168, 72, 104), dark: (244, 114, 182))
        default: return adaptive(light: (98, 84, 168), dark: (167, 139, 250))
        }
    }

    static func roleChipColor(_ tag: String) -> Color {
        switch tag.uppercased() {
        case "S": return Color(red: 21.0 / 255.0, green: 72.0 / 255.0, blue: 122.0 / 255.0)
        case "V", "AUX": return Color(red: 162.0 / 255.0, green: 98.0 / 255.0, blue: 12.0 / 255.0)
        case "O", "C": return Color(red: 20.0 / 255.0, green: 112.0 / 255.0, blue: 82.0 / 255.0)
        default: return Color(red: 78.0 / 255.0, green: 92.0 / 255.0, blue: 112.0 / 255.0)
        }
    }

    static func cleanCefr(_ raw: String) -> String {
        let up = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        for code in ["A1", "A2", "B1", "B2", "C1", "C2"] where up.contains(code) { return code }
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
