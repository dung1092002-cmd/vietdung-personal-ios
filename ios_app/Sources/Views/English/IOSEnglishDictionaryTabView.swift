import SwiftUI

/// Standalone full-screen Dictionary tab on iPadOS (2-column split, 1-column fallback at large Aa) & iPhone.
struct IOSEnglishDictionaryTabView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    @State private var inputBox: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar

            if isRegular && fontScale.basePx <= 20 {
                HStack(alignment: .top, spacing: 16) {
                    leftSearchAndListsPane
                        .frame(width: 320)
                    IOSEnglishDictionaryDetailPane(studio: studio, inputBox: $inputBox)
                        .frame(maxWidth: .infinity)
                }
            } else {
                leftSearchAndListsPane
                IOSEnglishDictionaryDetailPane(studio: studio, inputBox: $inputBox)
            }
        }
        .onAppear {
            inputBox = studio.dictQuery
            if studio.dictResponse == nil {
                studio.runDictionarySearch(studio.dictQuery, recordRecent: false)
            }
        }
        .onChange(of: studio.dictQuery) { next in
            if inputBox != next { inputBox = next }
        }
    }

    private var headerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("Từ điển")
                    .font(fontScale.font(.sectionTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                if let ctx = studio.returnContext {
                    Button("← \(ctx.label)") {
                        studio.restoreReturnContext { study.selectDay($0) }
                    }
                    .font(fontScale.font(.meta, weight: .semibold))
                    .buttonStyle(.borderedProminent)
                }
                Spacer(minLength: 4)
            }
            Text("Tra từ đơn (lifestyle), biến thể gốc (practices), cụm từ (take a shower), từ đồng hình (book n./v.) hoặc nghĩa Việt có/không dấu (thói quen / thoi quen).")
                .font(fontScale.font(.meta))
                .foregroundStyle(EnglishStudioIosTokens.mutedInk)
        }
        .appllamaCard(padding: 12)
    }

    private var leftSearchAndListsPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    TextField(
                        "",
                        text: $inputBox,
                        prompt: Text("Nhập từ Anh, cụm từ hoặc nghĩa Việt...").foregroundColor(EnglishStudioIosTokens.mutedInk)
                    )
                    .font(fontScale.font(.subbody))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    .submitLabel(.search)
                    .onSubmit {
                        studio.dictFilterMode = 0
                        studio.runDictionarySearch(inputBox, recordRecent: true)
                    }
                    if !inputBox.isEmpty {
                        Button("✕") {
                            inputBox = ""
                            studio.dictFilterMode = 0
                            studio.runDictionarySearch("", recordRecent: false)
                        }
                        .font(fontScale.font(.meta, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(EnglishStudioIosTokens.inputFieldBg)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(EnglishStudioIosTokens.inputFieldBorder, lineWidth: 1))

                Button("Tìm") {
                    studio.dictFilterMode = 0
                    studio.runDictionarySearch(inputBox, recordRecent: true)
                }
                .font(fontScale.font(.meta, weight: .bold))
                .buttonStyle(.borderedProminent)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    filterPill("Kết quả (\(studio.dictResponse?.matches.count ?? 0))", mode: 0)
                    filterPill("Gần đây (\(studio.dictState.recentQueries.count))", mode: 1)
                    filterPill("Yêu thích (\(studio.dictState.favoriteTerms.count))", mode: 2)
                    filterPill("Đã lưu ôn (\(studio.dictState.savedSenseCards.count))", mode: 3)
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if studio.dictFilterMode == 3 {
                        savedSensesList
                    } else {
                        matchedEntriesList
                    }
                }
            }
            .frame(maxHeight: isRegular ? 520 : 220)
        }
        .appllamaCard()
    }

    @ViewBuilder
    private var savedSensesList: some View {
        if studio.dictState.savedSenseCards.isEmpty {
            Text("Chưa có nghĩa nào được lưu ôn. Bấm '+ Lưu Nghĩa vào danh sách ôn' ở khung chi tiết.")
                .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk).padding(.vertical, 6)
        }
        ForEach(studio.dictState.savedSenseCards) { card in
            Button {
                studio.dictHighlightPos = card.pos
                studio.dictSelectedEntry = IOSOfflineDictionaryEngine.shared.getExact(card.term)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(card.term) (\(card.posVi) · Nghĩa #\(card.senseNumber))")
                        .font(fontScale.font(.subbody, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    Text(card.meaningVi)
                        .font(fontScale.font(.meta))
                        .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
                .background(AppllamaTokens.Semantic.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var matchedEntriesList: some View {
        let items = currentListEntries
        if items.isEmpty {
            Text(studio.dictFilterMode == 0 ? "Không có mục từ khớp." : "Danh sách đang trống.")
                .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk).padding(.vertical, 6)
        }
        ForEach(items) { entry in
            let active = studio.dictSelectedEntry?.key == entry.key
            Button { studio.dictSelectedEntry = entry } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        if active {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(EnglishStudioIosTokens.selectedRowBorder)
                        }
                        Text(entry.term)
                            .font(fontScale.font(.subbody, weight: active ? .bold : .semibold))
                            .foregroundStyle(active ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.titleInk)
                        Spacer()
                        if !entry.primaryCefr.isEmpty {
                            Text(entry.primaryCefr)
                                .font(fontScale.font(.meta, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(EnglishStudioIosTokens.cefrBadgeBg)
                                .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                                .clipShape(Capsule())
                        }
                    }
                    Text("\(entry.posSummary) · \(entry.shortMeaningVi)")
                        .font(fontScale.font(.meta))
                        .foregroundStyle(active ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.mutedInk)
                        .lineLimit(2)
                }
                .padding(9)
                .background(active ? EnglishStudioIosTokens.selectedRowBg : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(active ? EnglishStudioIosTokens.selectedRowBorder : Color.clear, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
    }

    private var currentListEntries: [IOSDictionaryEntry] {
        switch studio.dictFilterMode {
        case 1: return studio.dictState.recentQueries.compactMap { IOSOfflineDictionaryEngine.shared.getExact($0) }
        case 2: return studio.dictState.favoriteTerms.compactMap { IOSOfflineDictionaryEngine.shared.getExact($0) }
        default: return studio.dictResponse?.matches ?? []
        }
    }

    private func filterPill(_ title: String, mode: Int) -> some View {
        let active = studio.dictFilterMode == mode
        return Button(title) { studio.dictFilterMode = mode }
            .font(fontScale.font(.meta, weight: active ? .bold : .medium))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(active ? EnglishStudioIosTokens.goldAccent : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(active ? EnglishStudioIosTokens.goldCtaInk : EnglishStudioIosTokens.titleInk)
            .clipShape(Capsule(style: .continuous))
            .buttonStyle(.plain)
    }
}
