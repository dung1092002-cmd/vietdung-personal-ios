import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Quiet Luxury Practice Tab tokens matching PC PracticeTabTheme.cs (Inter typography, zero hex strings in views).
enum PracticeQuietTokens {
    static let creamBg        = Color(red: 246.0 / 255.0, green: 248.0 / 255.0, blue: 250.0 / 255.0)
    static let cardBg         = Color(red: 1.0, green: 1.0, blue: 1.0)
    static let navy           = Color(red: 21.0 / 255.0, green: 43.0 / 255.0, blue: 69.0 / 255.0)
    static let navyHeroEnd    = Color(red: 27.0 / 255.0, green: 54.0 / 255.0, blue: 86.0 / 255.0)
    static let gold           = Color(red: 246.0 / 255.0, green: 188.0 / 255.0, blue: 73.0 / 255.0)
    static let goldSoft       = Color(red: 255.0 / 255.0, green: 245.0 / 255.0, blue: 223.0 / 255.0)
    static let goldBadge      = Color(red: 253.0 / 255.0, green: 236.0 / 255.0, blue: 194.0 / 255.0)
    static let goldBronze     = Color(red: 150.0 / 255.0, green: 98.0 / 255.0, blue: 16.0 / 255.0)
    static let rememberBorder = Color(red: 243.0 / 255.0, green: 217.0 / 255.0, blue: 155.0 / 255.0)
    static let cardBorder     = Color(red: 226.0 / 255.0, green: 232.0 / 255.0, blue: 240.0 / 255.0)
    static let bodyInk        = Color(red: 36.0 / 255.0, green: 54.0 / 255.0, blue: 75.0 / 255.0)
    static let mutedInk       = Color(red: 100.0 / 255.0, green: 116.0 / 255.0, blue: 139.0 / 255.0)
    static let silverOnNavy   = Color.white.opacity(0.84)
    static let glassOnNavy    = Color.white.opacity(0.12)
    static let glassBorder    = Color.white.opacity(0.28)
    static let lhBlue         = Color(red: 57.0 / 255.0, green: 121.0 / 255.0, blue: 184.0 / 255.0)
    static let rhBronze       = Color(red: 191.0 / 255.0, green: 140.0 / 255.0, blue: 58.0 / 255.0)
    static let rhKeyTint      = Color(red: 255.0 / 255.0, green: 241.0 / 255.0, blue: 210.0 / 255.0)
    static let lhKeyTint      = Color(red: 237.0 / 255.0, green: 244.0 / 255.0, blue: 250.0 / 255.0)
    static let okBg           = Color(red: 230.0 / 255.0, green: 247.0 / 255.0, blue: 237.0 / 255.0)
    static let okBorder       = Color(red: 54.0 / 255.0, green: 160.0 / 255.0, blue: 102.0 / 255.0)
    static let okInk          = Color(red: 18.0 / 255.0, green: 106.0 / 255.0, blue: 60.0 / 255.0)
    static let errBg          = Color(red: 253.0 / 255.0, green: 237.0 / 255.0, blue: 235.0 / 255.0)
    static let errBorder      = Color(red: 210.0 / 255.0, green: 84.0 / 255.0, blue: 74.0 / 255.0)
    static let errInk         = Color(red: 148.0 / 255.0, green: 38.0 / 255.0, blue: 32.0 / 255.0)

    static func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        #if canImport(UIKit)
        let psName: String
        switch weight {
        case .bold, .heavy, .black: psName = "Inter-Bold"
        case .semibold: psName = "Inter-SemiBold"
        case .medium: psName = "Inter-Medium"
        default: psName = "Inter-Regular"
        }
        if UIFont(name: psName, size: size) != nil {
            return .custom(psName, size: size)
        }
        #endif
        return .system(size: size, weight: weight)
    }
}
