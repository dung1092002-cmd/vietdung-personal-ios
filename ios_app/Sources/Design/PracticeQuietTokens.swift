import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Role-based Light & Dark adaptive tokens for Piano Practice & Alfred Course (WCAG >= 4.5:1 normal text, zero raw hex in Views).
enum PracticeQuietTokens {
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

    // Adaptive canvas & card surfaces (never light background under dark UIKit chrome!)
    static let creamBg        = adaptive(light: (246, 248, 250), dark: (11, 16, 27))
    static let cardBg         = adaptive(light: (255, 255, 255), dark: (19, 28, 43))
    static let subtleBg       = adaptive(light: (238, 242, 247), dark: (28, 40, 60))
    static let cardBorder     = adaptive(light: (214, 224, 235), dark: (44, 60, 84))

    // Separated heading text ink vs dark-navy hero banner surface!
    static let headingInk     = adaptive(light: (21, 43, 69), dark: (241, 245, 249))
    static let bodyInk        = adaptive(light: (34, 51, 72), dark: (226, 232, 240))
    static let mutedInk       = adaptive(light: (74, 93, 115), dark: (168, 184, 204))

    // Always-dark navy hero card & reader top bar (always paired with white/gold text)
    static let navy           = Color(red: 21.0 / 255.0, green: 43.0 / 255.0, blue: 69.0 / 255.0)
    static let navyHeroEnd    = Color(red: 27.0 / 255.0, green: 54.0 / 255.0, blue: 86.0 / 255.0)
    static let darkInkOnGold  = Color(red: 16.0 / 255.0, green: 34.0 / 255.0, blue: 56.0 / 255.0)

    // Selected pill / active button pair
    static let activePillBg   = adaptive(light: (21, 43, 69), dark: (246, 188, 73))
    static let activePillInk  = adaptive(light: (255, 255, 255), dark: (16, 34, 56))

    // Gold CTA & warm callout banner pairs
    static let gold           = Color(red: 246.0 / 255.0, green: 188.0 / 255.0, blue: 73.0 / 255.0)
    static let goldSoft       = adaptive(light: (255, 245, 223), dark: (39, 32, 20))
    static let goldSoftInk    = adaptive(light: (21, 43, 69), dark: (248, 250, 252))
    static let goldBadge      = adaptive(light: (253, 236, 194), dark: (58, 45, 22))
    static let goldBronze     = adaptive(light: (138, 88, 10), dark: (250, 204, 96))
    static let rememberBorder = adaptive(light: (230, 196, 118), dark: (184, 138, 46))

    static let silverOnNavy   = Color.white.opacity(0.88)
    static let glassOnNavy    = Color.white.opacity(0.14)
    static let glassBorder    = Color.white.opacity(0.30)

    // Musical diagram & physical piano key tints (preserve white/ivory keybed contrast)
    static let scorePaperBg   = Color.white
    static let keyDarkWood    = Color(red: 21.0 / 255.0, green: 43.0 / 255.0, blue: 69.0 / 255.0)
    static let lhBlue         = adaptive(light: (38, 103, 168), dark: (116, 185, 255))
    static let rhBronze       = adaptive(light: (156, 104, 22), dark: (248, 198, 92))
    static let rhKeyTint      = Color(red: 255.0 / 255.0, green: 241.0 / 255.0, blue: 210.0 / 255.0)
    static let lhKeyTint      = Color(red: 237.0 / 255.0, green: 244.0 / 255.0, blue: 250.0 / 255.0)

    // Quiz feedback pairs (>= 7:1 contrast in both Light & Dark)
    static let okBg           = adaptive(light: (230, 247, 237), dark: (18, 52, 36))
    static let okBorder       = adaptive(light: (42, 148, 90), dark: (52, 211, 153))
    static let okInk          = adaptive(light: (16, 98, 54), dark: (187, 247, 208))
    static let errBg          = adaptive(light: (253, 237, 235), dark: (62, 24, 26))
    static let errBorder      = adaptive(light: (204, 74, 64), dark: (248, 113, 113))
    static let errInk         = adaptive(light: (142, 32, 26), dark: (254, 202, 202))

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
