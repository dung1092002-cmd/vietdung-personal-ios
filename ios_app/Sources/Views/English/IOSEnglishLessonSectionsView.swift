import SwiftUI

/// Detailed Lesson Sections (Ngữ pháp, Từ và mẫu câu + 40-Q Grammar Quiz, Nghe, Nói, Đọc song ngữ, Viết).
struct IOSEnglishLessonSectionsView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    @State private var swapSelections: [String: Int] = [:]
    @State private var showAllReadingTranslations: Bool = true

    private var curDay: Int { study.progress.currentDay }
    private var lesson: SeedEnglishLesson? { study.activeEnglishLesson }

    var body: some View {
        switch studio.lessonSection {
        case 0: grammarLectureSection
        case 1: grammarPatternsAndQuiz40Section
        case 2: listeningSection
        case 3: speakingSection
        case 4: bilingualReadingSection
        default: writingBridgeSection
        }
    }

    private var grammarLectureSection: some View {
        let cleanGoal = IOSEnglishOverviewAndLessonView.cleanCurriculumGoal(lesson?.goal)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Mục tiêu giáo trình Ngày \(curDay): \(cleanGoal)")
                .font(fontScale.font(.subbody, weight: .medium))
                .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EnglishStudioIosTokens.warmBannerBg)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(EnglishStudioIosTokens.warmBannerBorder, lineWidth: 1))

            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("Bài giảng Ngữ pháp & Chiến thuật Cambridge")
                        .font(fontScale.font(.cardTitle, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    Spacer()
                    grammarQuizButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bài giảng Ngữ pháp & Chiến thuật Cambridge")
                        .font(fontScale.font(.cardTitle, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    grammarQuizButton
                }
            }

            Text(lesson?.theory ?? "")
                .font(fontScale.font(.body))
                .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                .lineSpacing(5)
                .textSelection(.enabled)
        }
        .appllamaCard()
    }

    private var grammarQuizButton: some View {
        Button("🎯 Làm bài 40 câu Ngữ pháp") {
            if let deck = IOSQuiz40Catalog.shared.getGrammarDeck(forDay: curDay) {
                studio.activeQuiz40Deck = deck
            }
        }
        .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
    }

    private var grammarPatternsAndQuiz40Section: some View {
        let bundle = IOSQuiz40Catalog.shared.getPatterns(forDay: curDay)
        return VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bundle?.StructureTitleVi ?? "Từ và mẫu câu phục vụ Ngữ pháp Ngày \(curDay)")
                            .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        Text("Phân tích thành phần câu (S / V / C / Aux / O) — tách riêng khỏi Từ mới Oxford theo lịch.")
                            .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    }
                    Spacer()
                    grammarQuizButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(bundle?.StructureTitleVi ?? "Từ và mẫu câu phục vụ Ngữ pháp Ngày \(curDay)")
                        .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    grammarQuizButton
                }
            }
            .appllamaCard()

            ForEach(bundle?.Groups ?? []) { grp in
                VStack(alignment: .leading, spacing: 8) {
                    Text(grp.GroupTitleVi).font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    Text(grp.GroupRuleNoteVi).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    ForEach(grp.Cards) { card in
                        patternCardView(card)
                    }
                }
                .appllamaCard()
            }
        }
    }

    private func patternCardView(_ card: IOSGrammarPatternCard) -> some View {
        let picked = swapSelections[card.CardId]
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(card.PatternFormula).font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                Spacer()
                Button("🇬🇧 UK") { AppllamaSpeechService.shared.speakUk(card.SentenceEn) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                Button("🇺🇸 US") { AppllamaSpeechService.shared.speakUs(card.SentenceEn) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(card.RoleSpans.enumerated()), id: \.offset) { _, sp in
                        HStack(spacing: 4) {
                            Text(sp.RoleTag).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(EnglishStudioIosTokens.roleChipColor(sp.RoleTag)).clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(sp.Text).font(fontScale.font(.subbody, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        }
                    }
                }
            }
            Text(card.TranslationVi).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            VStack(alignment: .leading, spacing: 4) {
                Text("Thử thay từ: \(card.SwapDrill.StemEn)").font(fontScale.font(.meta, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                HStack {
                    ForEach(Array(card.SwapDrill.Choices.enumerated()), id: \.offset) { cIdx, ch in
                        Button(ch) { swapSelections[card.CardId] = cIdx }
                            .font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.bordered)
                    }
                }
                if let p = picked, p < card.SwapDrill.ChoiceFeedbacksVi.count {
                    Text(card.SwapDrill.ChoiceFeedbacksVi[p]).font(fontScale.font(.meta))
                        .foregroundStyle(p == card.SwapDrill.CorrectIndex ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.warning)
                }
            }
        }
        .appllamaSubPanel()
    }

    private var listeningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lesson?.listeningTitle ?? "Nghe hội thoại học thuật")
                    .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                Spacer()
                Button("▶ Nghe UK") { AppllamaSpeechService.shared.speakUk(lesson?.listeningTranscript ?? "") }
                    .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                Button("▶ Nghe US") { AppllamaSpeechService.shared.speakUs(lesson?.listeningTranscript ?? "") }
                    .font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
            Text(lesson?.listeningTranscript ?? "")
                .font(fontScale.font(.body)).foregroundStyle(EnglishStudioIosTokens.bodyInk).lineSpacing(4).textSelection(.enabled)
        }
        .appllamaCard()
    }

    private var speakingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Luyện phản xạ Nói theo cấu trúc Ngày \(curDay)")
                .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text("Đọc to từng câu mẫu theo giọng Anh–Anh hoặc Anh–Mỹ, chú ý trọng âm từ khóa và nối âm cuối câu.")
                .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            ForEach(study.activeDayWords.prefix(6)) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(w.exampleEn).font(fontScale.font(.body, weight: .medium)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        Text(w.exampleVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    }
                    Spacer()
                    Button("🔊 Mẫu") { AppllamaSpeechService.shared.speakUk(w.exampleEn) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                }
                .appllamaSubPanel()
            }
        }
        .appllamaCard()
    }

    private var bilingualReadingSection: some View {
        let sentences = (lesson?.readingBody ?? "").components(separatedBy: ". ").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lesson?.readingTitle ?? "Đọc song ngữ")
                    .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                Spacer()
                Toggle("Hiện ghi chú", isOn: $showAllReadingTranslations).font(fontScale.font(.meta)).fixedSize()
                Button("🔊 Nghe bài") { AppllamaSpeechService.shared.speakUk(String((lesson?.readingBody ?? "").prefix(600))) }
                    .font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
            ForEach(Array(sentences.enumerated()), id: \.offset) { idx, s in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(idx + 1). \(s.hasSuffix(".") ? s : s + ".")")
                        .font(fontScale.font(.body, weight: .medium)).foregroundStyle(EnglishStudioIosTokens.bodyInk).textSelection(.enabled)
                    if showAllReadingTranslations {
                        Button("Tra nhanh từ đầu câu") {
                            let firstWord = s.split(separator: " ").first.map(String.init) ?? ""
                            studio.openQuickLookup(firstWord)
                        }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                    }
                }
                .appllamaSubPanel()
            }
        }
        .appllamaCard()
    }

    private var writingBridgeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Luyện viết ứng dụng & Chuyển sang IELTS Writing Task 1 / Task 2")
                .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text("Phần IELTS Writing đã được tách riêng thành Writing Task 1 (có biểu đồ/bản đồ/quy trình ngoại tuyến) và Writing Task 2 cho toàn bộ 360 ngày.")
                .font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            HStack {
                Button("Mở Writing Task 1 (Ngày \(curDay)) →") {
                    studio.selectIeltsMode(0); studio.activeTab = IOSEnglishTabId.ielts
                }.font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                Button("Mở Writing Task 2 (Ngày \(curDay)) →") {
                    studio.selectIeltsMode(2); studio.activeTab = IOSEnglishTabId.ielts
                }.font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
        }
        .appllamaCard()
    }
}
