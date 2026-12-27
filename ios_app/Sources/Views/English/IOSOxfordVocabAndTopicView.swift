import SwiftUI

/// Dedicated Oxford Vocabulary Tab: Từ mới theo ngày (default) | Theo chủ đề | Ôn đến hạn.
struct IOSOxfordVocabAndTopicView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    @State private var topicQuery: String = ""
    @State private var cefrFilter: String = "ALL"
    @State private var hideMeanings: Bool = false
    @State private var showExampleVi: Bool = true
    @State private var revealedWordIds: Set<String> = []

    var body: some View {
        let ox = IOSOxfordCatalog.shared
        let _ = ox.ensureLoaded()
        let dueCount = IOSOxfordSrsEngine.dueQueue(studio.oxfordCourse, todayVn: studio.todayVnKey).count

        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    subModePill("Từ mới theo ngày", mode: 0)
                    subModePill("Theo chủ đề (\(ox.topics.count))", mode: 1)
                    subModePill("Ôn đến hạn (\(dueCount))", mode: 2)
                }
            }
            .appllamaCard(padding: 12)

            if studio.vocabSubMode == 1 {
                semanticTopicBrowserSection(ox: ox)
            } else {
                IOSOxfordDailySessionView(studio: studio, study: study, isRegular: isRegular)
            }
        }
    }

    private func subModePill(_ label: String, mode: Int) -> some View {
        let active = studio.vocabSubMode == mode
        return Button {
            AppllamaHaptics.selection()
            studio.vocabSubMode = mode
        } label: {
            Text(label)
                .font(fontScale.font(.subbody, weight: active ? .bold : .semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(active ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
                .foregroundStyle(active ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func semanticTopicBrowserSection(ox: IOSOxfordCatalog) -> some View {
        let matchedParts = ox.searchParts(topicQuery, cefr: cefrFilter)
        let activePart = ox.getPart(studio.selectedTopicPartId) ?? matchedParts.first ?? ox.parts.first

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    TextField(
                        "",
                        text: $topicQuery,
                        prompt: Text("Tìm chủ đề, tình huống hoặc từ tiếng Việt/Anh...").foregroundColor(EnglishStudioIosTokens.mutedInk)
                    )
                    .font(fontScale.font(.subbody))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if !topicQuery.isEmpty {
                        Button("✕") { topicQuery = "" }
                            .font(fontScale.font(.meta, weight: .bold))
                            .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(EnglishStudioIosTokens.inputFieldBg)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(EnglishStudioIosTokens.inputFieldBorder, lineWidth: 1))

                Menu("CEFR: \(cefrFilter)") {
                    ForEach(["ALL", "A1", "A2", "B1", "B2"], id: \.self) { lv in
                        Button(lv == "ALL" ? "Tất cả A1–B2" : lv) { cefrFilter = lv }
                    }
                }
                .font(fontScale.font(.meta, weight: .bold))
            }
            .appllamaCard(padding: 12)

            if isRegular && fontScale.basePx <= 20 {
                HStack(alignment: .top, spacing: 16) {
                    topicPartListColumn(parts: matchedParts).frame(width: 295)
                    if let activePart {
                        topicWordsDetail(ox: ox, part: activePart).frame(maxWidth: .infinity)
                    }
                }
            } else {
                topicPartListColumn(parts: matchedParts)
                if let activePart {
                    topicWordsDetail(ox: ox, part: activePart)
                }
            }
        }
    }

    private func topicWordsDetail(ox: IOSOxfordCatalog, part: IOSOxfordTopicPart) -> some View {
        let fullWords = part.wordIds.compactMap { ox.byId[$0] }
        return IOSOxfordWordCardsColumnView(
            studio: studio, study: study, partId: part.partId,
            heading: part.displayTitleWithTotal, subtitle: part.situationVi,
            words: fullWords, fullPartCount: fullWords.count, isScheduledSession: false,
            hideMeanings: $hideMeanings, showExampleVi: $showExampleVi, revealedWordIds: $revealedWordIds, onNextSlice: nil
        )
    }

    private func topicPartListColumn(parts: [IOSOxfordTopicPart]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                Text("34 Chủ đề · \(parts.count) phần khớp (xem trước không đổi lịch)")
                    .font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                ForEach(parts) { part in
                    let sel = part.partId.caseInsensitiveCompare(studio.selectedTopicPartId) == .orderedSame
                    let learned = part.wordIds.filter { studio.oxfordCourse.cards[$0] != nil }.count
                    Button { studio.selectedTopicPartId = part.partId } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                if sel { Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(EnglishStudioIosTokens.selectedRowBorder) }
                                Text(part.displayTitleWithTotal)
                                    .font(fontScale.font(.subbody, weight: sel ? .bold : .semibold))
                                    .foregroundStyle(sel ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.titleInk)
                                Spacer()
                                Text(learned > 0 ? "\(learned)/\(part.wordIds.count) từ" : "\(part.wordIds.count) từ")
                                    .font(fontScale.font(.meta, weight: .semibold)).appllamaTabular()
                                    .foregroundStyle(learned >= part.wordIds.count ? AppllamaTokens.Semantic.positive : EnglishStudioIosTokens.cefrBadgeInk)
                            }
                            Text(part.situationVi)
                                .font(fontScale.font(.meta))
                                .foregroundStyle(sel ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.mutedInk)
                                .lineLimit(2)
                        }
                        .padding(9)
                        .background(sel ? EnglishStudioIosTokens.selectedRowBg : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(sel ? EnglishStudioIosTokens.selectedRowBorder : Color.clear, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: isRegular ? 540 : 230)
        .appllamaCard()
    }
}
