import SwiftUI

/// Reusable Aa-scaled Word Cards Column used by both Daily Scheduled Slices & Full Topic Browser.
struct IOSOxfordWordCardsColumnView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    let partId: String
    let heading: String
    let subtitle: String
    let words: [IOSOxfordWordEntry]
    let fullPartCount: Int
    let isScheduledSession: Bool
    @Binding var hideMeanings: Bool
    @Binding var showExampleVi: Bool
    @Binding var revealedWordIds: Set<String>
    let onNextSlice: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            partHeaderCard

            ForEach(Array(words.enumerated()), id: \.element.id) { idx, w in
                wordCard(idx: idx + 1, w: w)
            }

            if isScheduledSession {
                Button {
                    for w in words {
                        studio.markOxfordWordLearned(w.id, hard: false)
                        if !study.progress.masteredTerms.contains(w.term.lowercased()) { study.toggleMasteredWord(w.term) }
                    }
                    onNextSlice?()
                } label: {
                    Text(onNextSlice != nil ? "✓ Đánh dấu xong phần này & Tiếp tục phần kế →" : "✓ Hoàn tất các từ của phần cuối buổi")
                        .font(fontScale.font(.subbody, weight: .bold))
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(EnglishStudioIosTokens.goldAccent)
                        .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var partHeaderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading)
                .font(fontScale.font(.sectionTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text("\(subtitle)  ·  \(words.count) từ")
                .font(fontScale.font(.subbody))
                .foregroundStyle(EnglishStudioIosTokens.mutedInk)

            if isScheduledSession && words.count < fullPartCount {
                Text("Lưu ý phạm vi: Buổi hôm nay học \(words.count)/\(fullPartCount) từ của phần này (phần còn lại chuyển sang buổi kế). Bộ 40 câu & Bài đọc IELTS dưới đây bao gồm trọn \(fullPartCount) từ của cả phần.")
                    .font(fontScale.font(.meta))
                    .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(EnglishStudioIosTokens.warmBannerBg)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(EnglishStudioIosTokens.warmBannerBorder, lineWidth: 1))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button(hideMeanings ? "Hiện nghĩa Việt" : "Giấu nghĩa") { hideMeanings.toggle(); revealedWordIds.removeAll() }
                        .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
                    Button(showExampleVi ? "Ẩn dịch ví dụ" : "Hiện dịch ví dụ") { showExampleVi.toggle() }
                        .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
                    Button("🎯 Bộ 40 câu toàn phần (\(fullPartCount) từ)") {
                        if let deck = IOSQuiz40Catalog.shared.getOxfordDeck(forPartId: partId) { studio.activeQuiz40Deck = deck }
                    }
                    .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                    Button("📖 Đọc bài IELTS toàn phần") {
                        if let test = IOSIeltsReadingCatalog.shared.makeTopicTest(partId: partId) {
                            studio.activeReadingTest = test; studio.selectIeltsMode(1); studio.activeTab = IOSEnglishTabId.ielts
                        }
                    }
                    .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
                }
            }
        }
        .appllamaCard()
    }

    private func wordCard(idx: Int, w: IOSOxfordWordEntry) -> some View {
        let isLearned = studio.oxfordCourse.cards[w.id] != nil
        let showVi = !hideMeanings || revealedWordIds.contains(w.id)
        return VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { wordHeaderLead(idx: idx, w: w); Spacer(); wordAudioButtons(w: w) }
                VStack(alignment: .leading, spacing: 6) { wordHeaderLead(idx: idx, w: w); wordAudioButtons(w: w) }
            }
            Text("UK \(w.ukIpa)   ·   US \(w.usIpa.isEmpty ? "—" : w.usIpa)")
                .font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.mutedInk)

            if showVi {
                Text(w.meaningVi)
                    .font(fontScale.font(.cardTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Button("Tự nhớ nghĩa — Chạm để hiện nghĩa") { revealedWordIds.insert(w.id) }
                    .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
            }

            if !w.exampleEn.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(w.exampleEn)
                        .font(fontScale.font(.body, italic: true))
                        .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                        .textSelection(.enabled)
                    if showExampleVi && !w.exampleVi.isEmpty {
                        Text(w.exampleVi)
                            .font(fontScale.font(.subbody))
                            .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    }
                }
                .appllamaSubPanel()
            }

            if isScheduledSession {
                HStack(spacing: 8) {
                    Button(isLearned ? "✓ Đã học (+SRS)" : "✓ Đã học") {
                        studio.markOxfordWordLearned(w.id, hard: false)
                        if !study.progress.masteredTerms.contains(w.term.lowercased()) { study.toggleMasteredWord(w.term) }
                    }
                    .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                    Button("↺ Từ khó") { studio.markOxfordWordLearned(w.id, hard: true) }
                        .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
                }
            }
        }
        .appllamaCard(padding: 14)
    }

    private func wordHeaderLead(idx: Int, w: IOSOxfordWordEntry) -> some View {
        HStack(spacing: 8) {
            Text("\(idx). \(w.term)").font(fontScale.font(.heroWord, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            if !w.cefr.isEmpty {
                Text(w.cefr).font(fontScale.font(.meta, weight: .bold))
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(EnglishStudioIosTokens.cefrBadgeBg)
                    .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                    .clipShape(Capsule())
            }
            Text(EnglishStudioIosTokens.shortPosVi(w.pos)).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
        }
    }

    private func wordAudioButtons(w: IOSOxfordWordEntry) -> some View {
        HStack(spacing: 6) {
            Button("🇬🇧 UK") { AppllamaSpeechService.shared.speakUk(w.term) }.font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
            Button("🇺🇸 US") { AppllamaSpeechService.shared.speakUs(w.term) }.font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
        }
    }
}
