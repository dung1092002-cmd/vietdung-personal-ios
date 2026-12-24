import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Appllama + Quiet Luxury 3-Tier Design Tokens (90-8-2 Ratio, Day-1 Light & Dark, Continuous Squircle).
enum AppllamaTokens {
    enum Primitive {
        static let ivory50      = Color(red: 0.984, green: 0.984, blue: 0.976) // #FBFBF9
        static let paper0       = Color(red: 1.000, green: 1.000, blue: 1.000) // #FFFFFF
        static let stone100     = Color(red: 0.953, green: 0.949, blue: 0.937) // #F3F2EF
        static let obsidian950  = Color(red: 0.043, green: 0.059, blue: 0.090) // #0B0F17
        static let obsidian900  = Color(red: 0.075, green: 0.102, blue: 0.149) // #131A26
        static let obsidian800  = Color(red: 0.114, green: 0.153, blue: 0.220) // #1D2738
        static let navyBrand    = Color(red: 0.063, green: 0.180, blue: 0.325) // #102E53
        static let goldBrand    = Color(red: 0.949, green: 0.788, blue: 0.455) // #F2C974
        static let emerald600   = Color(red: 0.086, green: 0.639, blue: 0.290)
        static let amber600     = Color(red: 0.851, green: 0.467, blue: 0.024)
        static let crimson600   = Color(red: 0.863, green: 0.149, blue: 0.149)
        static let studioRow1   = Color(red: 0.078, green: 0.114, blue: 0.169)
        static let studioRow2   = Color(red: 0.059, green: 0.090, blue: 0.141)
        static let studioPill   = Color(red: 0.086, green: 0.133, blue: 0.204)
        static let studioActive = Color(red: 0.133, green: 0.216, blue: 0.329)
        static let studioBorder = Color(red: 0.227, green: 0.322, blue: 0.447)
        static let studioAqua   = Color(red: 0.306, green: 0.706, blue: 0.933)
        static let studioIce    = Color(red: 0.690, green: 0.894, blue: 0.996)
        static let feltCrimson  = Color(red: 0.361, green: 0.110, blue: 0.141)
        static let sheetPillBg = Color(red: 0.137, green: 0.106, blue: 0.271); static let sheetCursorBlue = Color(red: 0.357, green: 0.710, blue: 0.973)
    }

    enum Semantic {
        static var canvas: Color {
            adaptive(light: UIColor(red: 0.984, green: 0.984, blue: 0.976, alpha: 1),
                     dark: UIColor(red: 0.043, green: 0.059, blue: 0.090, alpha: 1))
        }
        static var surfaceElevated: Color {
            adaptive(light: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1),
                     dark: UIColor(red: 0.075, green: 0.102, blue: 0.149, alpha: 1))
        }
        static var surfaceSubtle: Color {
            adaptive(light: UIColor(red: 0.953, green: 0.949, blue: 0.937, alpha: 1),
                     dark: UIColor(red: 0.114, green: 0.153, blue: 0.220, alpha: 1))
        }
        static var hairline: Color {
            adaptive(light: UIColor(white: 0.0, alpha: 0.08),
                     dark: UIColor(white: 1.0, alpha: 0.10))
        }
        static var accent: Color {
            adaptive(light: UIColor(red: 0.063, green: 0.180, blue: 0.325, alpha: 1),
                     dark: UIColor(red: 0.949, green: 0.788, blue: 0.455, alpha: 1))
        }
        static var accentForeground: Color {
            adaptive(light: .white,
                     dark: UIColor(red: 0.043, green: 0.059, blue: 0.090, alpha: 1))
        }
        static let positive = Primitive.emerald600
        static let warning  = Primitive.amber600
        static let danger   = Primitive.crimson600

        private static func adaptive(light: UIColor, dark: UIColor) -> Color {
            #if canImport(UIKit)
            return Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
            #else
            return Color.primary
            #endif
        }
    }

    enum Space {
        static let s4: CGFloat  = 4
        static let s8: CGFloat  = 8
        static let s12: CGFloat = 12
        static let s16: CGFloat = 16
        static let s24: CGFloat = 24
        static let s32: CGFloat = 32
    }

    enum Radius {
        static let control: CGFloat = 10
        static let panel: CGFloat   = 12
        static let card: CGFloat    = 16
    }

    static var hairlineWidth: CGFloat {
        #if canImport(UIKit)
        return 1.0 / max(1.0, UIScreen.main.scale)
        #else
        return 1.0
        #endif
    }
}

enum AppllamaScreenState: Equatable {
    case skeleton
    case empty(title: String, detail: String, actionLabel: String)
    case populated
    case error(message: String)
    case mutating
}

/// Tactile <150ms spring press feedback with automatic Reduce Motion opacity fallback.
struct AppllamaPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.84 : 1.0)
            .animation(
                reduceMotion
                    ? .linear(duration: 0.10)
                    : .spring(response: 0.24, dampingFraction: 0.82),
                value: configuration.isPressed
            )
    }
}

struct AppllamaCardModifier: ViewModifier {
    var padded: CGFloat = AppllamaTokens.Space.s16

    func body(content: Content) -> some View {
        content
            .padding(padded)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppllamaTokens.Semantic.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: AppllamaTokens.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppllamaTokens.Radius.card, style: .continuous)
                    .stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth)
            )
    }
}

extension View {
    func appllamaCard(padding: CGFloat = AppllamaTokens.Space.s16) -> some View {
        modifier(AppllamaCardModifier(padded: padding))
    }

    func appllamaSubPanel() -> some View {
        padding(AppllamaTokens.Space.s12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppllamaTokens.Semantic.surfaceSubtle)
            .clipShape(RoundedRectangle(cornerRadius: AppllamaTokens.Radius.panel, style: .continuous))
    }

    func appllamaTabular() -> some View {
        self.monospacedDigit()
    }

    /// Prevents full-bleed stretched single-column lines on iPad regular width.
    func appllamaReadableColumn(isRegular: Bool, maxWidth: CGFloat = 920) -> some View {
        frame(maxWidth: isRegular ? maxWidth : .infinity, alignment: .leading)
            .padding(.horizontal, isRegular ? AppllamaTokens.Space.s24 : AppllamaTokens.Space.s16)
            .padding(.vertical, AppllamaTokens.Space.s16)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

struct AppllamaHeroBanner: View {
    let eyebrow: String
    let icon: String
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var actionIcon: String = "arrow.right"
    var onAction: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack(spacing: AppllamaTokens.Space.s8) {
                Image("BrandLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Label(eyebrow.uppercased(), systemImage: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                    .symbolRenderingMode(.hierarchical)
            }
            Text(title)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let onAction {
                Button(action: onAction) {
                    Label(actionTitle, systemImage: actionIcon)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, AppllamaTokens.Space.s16)
                        .padding(.vertical, AppllamaTokens.Space.s8)
                        .background(AppllamaTokens.Primitive.goldBrand)
                        .foregroundStyle(AppllamaTokens.Primitive.obsidian950)
                        .clipShape(Capsule(style: .continuous))
                }
                .buttonStyle(AppllamaPressStyle())
            }
        }
        .padding(AppllamaTokens.Space.s24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppllamaTokens.Primitive.navyBrand)
        .clipShape(RoundedRectangle(cornerRadius: AppllamaTokens.Radius.card, style: .continuous))
    }
}

struct AppllamaSkeletonCard: View {
    var rows: Int = 3
    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            ForEach(0..<rows, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(AppllamaTokens.Semantic.surfaceSubtle)
                    .frame(maxWidth: idx == rows - 1 ? 180 : .infinity)
                    .frame(height: idx == 0 ? 20 : 14)
            }
        }
        .redacted(reason: .placeholder)
        .appllamaCard()
    }
}

struct AppllamaEmptyStateCard: View {
    let icon: String
    let title: String
    let detail: String
    var ctaTitle: String? = nil
    var onTap: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: AppllamaTokens.Space.s12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.hierarchical)
            Text(title).font(.headline).multilineTextAlignment(.center)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let ctaTitle, let onTap {
                Button(ctaTitle, action: onTap)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(AppllamaTokens.Space.s24)
        .frame(maxWidth: .infinity)
        .appllamaCard()
    }
}
