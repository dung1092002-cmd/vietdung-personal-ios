import SwiftUI

/// Standalone full-screen Dictionary tab on iPadOS (2-column split) & iPhone (adaptive stack).
struct IOSEnglishDictionaryTabView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    let isRegular: Bool

    @State private var inputBox: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar

            if isRegular {
                HStack(alignment: .top, spacing: 16) {
                    leftSearchAndListsPane
                        .frame(width: 315)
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
                Text("Từ điển").font(.title3.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                if let ctx = studio.returnContext {
                    Button("← \(ctx.label)") {
                        studio.restoreReturnContext { study.selectDay($0) }
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                }
                Spacer(minLength: 4)
            }
            Text("Tra từ đơn (lifestyle), biến thể gốc (practices), cụm từ (take a shower), từ đồng hình (book n./v.) hoặc nghĩa Việt có/không dấu (thói quen / thoi quen).")
                .font(.caption).foregroundStyle(.secondary)
        }
        .appllamaCard(padding: 12)
    }

    private var leftSearchAndListsPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                TextField("Nhập từ Anh, cụm từ hoặc nghĩa Việt...", text: $inputBox)
                    .textFieldStyle(.roundedBorder)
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
                    .buttonStyle(.bordered)
                }
                Button("Tìm") {
                    studio.dictFilterMode = 0
                    studio.runDictionarySearch(inputBox, recordRecent: true)
                }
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
                .font(.caption).foregroundStyle(.secondary).padding(.vertical, 6)
        }
        ForEach(studio.dictState.savedSenseCards) { card in
            Button {
                studio.dictHighlightPos = card.pos
                studio.dictSelectedEntry = IOSOfflineDictionaryEngine.shared.getExact(card.term)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(card.term) (\(card.posVi) · Nghĩa #\(card.senseNumber))").font(.subheadline.weight(.bold))
                    Text(card.meaningVi).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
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
                .font(.caption).foregroundStyle(.secondary).padding(.vertical, 6)
        }
        ForEach(items) { entry in
            let active = studio.dictSelectedEntry?.key == entry.key
            Button {
                studio.dictSelectedEntry = entry
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(entry.term).font(.subheadline.weight(active ? .bold : .semibold))
                        Spacer()
                        if !entry.primaryCefr.isEmpty {
                            Text(entry.primaryCefr).font(.caption2.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                        }
                    }
                    Text("\(entry.posSummary) · \(entry.shortMeaningVi)")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(8)
                .background(active ? EnglishStudioIosTokens.softSelectionBg : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
            .font(.caption.weight(active ? .bold : .medium))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(active ? EnglishStudioIosTokens.goldAccent : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(active ? EnglishStudioIosTokens.navyPrimary : Color.primary)
            .clipShape(Capsule(style: .continuous))
            .buttonStyle(.plain)
    }
}
