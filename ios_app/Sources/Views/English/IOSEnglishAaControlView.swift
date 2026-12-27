import SwiftUI

/// Shared Aa font-size selector button + popover with active checkmark, live preview & Reset to Default (18px).
struct IOSEnglishAaControlView: View {
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    @State private var showPopover: Bool = false

    var body: some View {
        Button {
            AppllamaHaptics.selection()
            showPopover = true
        } label: {
            HStack(spacing: 4) {
                Text("Aa")
                    .font(.system(size: 13.5, weight: .bold, design: .serif))
                Text("\(fontScale.basePx)")
                    .font(.system(size: 12.5, weight: .bold))
                    .appllamaTabular()
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(EnglishStudioIosTokens.selectedRowBg)
            .foregroundStyle(EnglishStudioIosTokens.selectedRowInk)
            .clipShape(Capsule(style: .continuous))
            .overlay(Capsule(style: .continuous).stroke(EnglishStudioIosTokens.selectedRowBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cỡ chữ bài học Aa \(fontScale.basePx) pixel")
        .popover(isPresented: $showPopover, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            aaPickerContent
                .frame(minWidth: 310, idealWidth: 340)
                .presentationDetents([.medium])
        }
    }

    private var aaPickerContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Cỡ chữ Tiếng Anh & Từ điển")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                Spacer()
                Button("Đóng") { showPopover = false }
                    .font(.subheadline.weight(.semibold))
            }

            HStack(spacing: 8) {
                ForEach(IOSEnglishFontScaleStore.validLevels, id: \.self) { px in
                    let active = fontScale.basePx == px
                    Button {
                        AppllamaHaptics.selection()
                        fontScale.basePx = px
                    } label: {
                        HStack(spacing: 4) {
                            if active { Image(systemName: "checkmark").font(.caption2.weight(.bold)) }
                            Text("\(px)")
                                .font(.subheadline.weight(active ? .bold : .semibold))
                                .appllamaTabular()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(active ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
                        .foregroundStyle(active ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Mẫu xem trước (\(fontScale.basePx)px):")
                    .font(fontScale.font(.meta, weight: .semibold))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("bath")
                        .font(fontScale.font(.heroWord, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    Text("A1")
                        .font(fontScale.font(.meta, weight: .bold))
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(EnglishStudioIosTokens.cefrBadgeBg)
                        .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                        .clipShape(Capsule())
                }
                Text("UK /bɑːθ/  ·  US /bæθ/")
                    .font(fontScale.font(.ipa))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                Text("Danh từ — bồn tắm; sự tắm bồn")
                    .font(fontScale.font(.cardTitle, weight: .semibold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                Text("After a long run, a warm bath helps relax tired muscles.")
                    .font(fontScale.font(.body, italic: true))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppllamaTokens.Semantic.surfaceSubtle)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            HStack {
                Text("Áp dụng ngay cho cả 5 tab & lưu tự động.")
                    .font(.caption)
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                Spacer()
                Button("↺ Mặc định (18)") {
                    AppllamaHaptics.selection()
                    fontScale.resetToDefault()
                }
                .font(.caption.weight(.bold))
                .buttonStyle(.bordered)
                .disabled(fontScale.basePx == IOSEnglishFontScaleStore.defaultPx)
            }
        }
        .padding(16)
        .background(AppllamaTokens.Semantic.surfaceElevated)
    }
}
