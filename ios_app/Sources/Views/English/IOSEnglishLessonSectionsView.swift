import SwiftUI

/// Detailed Lesson Sections (Ngữ pháp, Từ và mẫu câu + 40-Q Grammar Quiz, Nghe, Nói, Đọc song ngữ, Viết).
struct IOSEnglishLessonSectionsView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore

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
        VStack(alignment: .leading, spacing: 12) {
            if let goal = lesson?.goal, !goal.isEmpty {
                Text("Mục tiêu ngày: \(goal)")
                    .font(.subheadline)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(EnglishStudioIosTokens.warmBannerBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            HStack {
                Text("Bài giảng Ngữ pháp & Chiến thuật Cambridge").font(.headline)
                Spacer()
                Button("🎯 Làm bài 40 câu Ngữ pháp") {
                    if let deck = IOSQuiz40Catalog.shared.getGrammarDeck(forDay: curDay) {
                        studio.activeQuiz40Deck = deck
                    }
                }
                .font(.caption.weight(.bold)).buttonStyle(.borderedProminent)
            }
            Text(lesson?.theory ?? "")
                .font(.system(size: studio.lectureFontPx))
                .lineSpacing(5)
                .textSelection(.enabled)
        }
        .appllamaCard()
    }

    private var grammarPatternsAndQuiz40Section: some View {
        let bundle = IOSQuiz40Catalog.shared.getPatterns(forDay: curDay)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bundle?.StructureTitleVi ?? "Từ và mẫu câu phục vụ Ngữ pháp Ngày \(curDay)").font(.headline)
                    Text("Phân tích thành phần câu (S / V / C / Aux / O) — không trộn sang Từ vựng chủ đề Oxford.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("🎯 Kiểm tra 40 câu Ngữ pháp") {
                    if let deck = IOSQuiz40Catalog.shared.getGrammarDeck(forDay: curDay) {
                        studio.activeQuiz40Deck = deck
                    }
                }
                .font(.caption.weight(.bold)).buttonStyle(.borderedProminent)
            }
            .appllamaCard()

            ForEach(bundle?.Groups ?? []) { grp in
                VStack(alignment: .leading, spacing: 8) {
                    Text(grp.GroupTitleVi).font(.headline).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                    Text(grp.GroupRuleNoteVi).font(.caption).foregroundStyle(.secondary)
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
                Text(card.PatternFormula).font(.caption.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                Spacer()
                Button("🇬🇧 UK") { AppllamaSpeechService.shared.speakUk(card.SentenceEn) }.font(.caption2).buttonStyle(.bordered)
                Button("🇺🇸 US") { AppllamaSpeechService.shared.speakUs(card.SentenceEn) }.font(.caption2).buttonStyle(.bordered)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(card.RoleSpans.enumerated()), id: \.offset) { _, sp in
                        HStack(spacing: 4) {
                            Text(sp.RoleTag).font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(EnglishStudioIosTokens.roleChipColor(sp.RoleTag)).clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(sp.Text).font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            Text(card.TranslationVi).font(.caption).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text("Thử thay từ: \(card.SwapDrill.StemEn)").font(.caption.weight(.semibold))
                HStack {
                    ForEach(Array(card.SwapDrill.Choices.enumerated()), id: \.offset) { cIdx, ch in
                        Button(ch) { swapSelections[card.CardId] = cIdx }
                            .font(.caption.weight(.semibold)).buttonStyle(.bordered)
                    }
                }
                if let p = picked, p < card.SwapDrill.ChoiceFeedbacksVi.count {
                    Text(card.SwapDrill.ChoiceFeedbacksVi[p]).font(.caption2)
                        .foregroundStyle(p == card.SwapDrill.CorrectIndex ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.warning)
                }
            }
        }
        .appllamaSubPanel()
    }

    private var listeningSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lesson?.listeningTitle ?? "Nghe hội thoại học thuật").font(.headline)
                Spacer()
                Button("▶ Nghe UK") { AppllamaSpeechService.shared.speakUk(lesson?.listeningTranscript ?? "") }.buttonStyle(.borderedProminent)
                Button("▶ Nghe US") { AppllamaSpeechService.shared.speakUs(lesson?.listeningTranscript ?? "") }.buttonStyle(.bordered)
            }
            Text(lesson?.listeningTranscript ?? "").font(.system(size: studio.lectureFontPx - 1)).lineSpacing(4).textSelection(.enabled)
        }
        .appllamaCard()
    }

    private var speakingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Luyện phản xạ Nói theo cấu trúc Ngày \(curDay)").font(.headline)
            Text("Đọc to từng câu mẫu theo giọng Anh–Anh hoặc Anh–Mỹ, chú ý trọng âm từ khóa và nối âm cuối câu.")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(study.activeDayWords.prefix(6)) { w in
                HStack {
                    VStack(alignment: .leading) {
                        Text(w.exampleEn).font(.subheadline.weight(.medium))
                        Text(w.exampleVi).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("🔊 Mẫu") { AppllamaSpeechService.shared.speakUk(w.exampleEn) }.font(.caption).buttonStyle(.bordered)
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
                Text(lesson?.readingTitle ?? "Đọc song ngữ").font(.headline)
                Spacer()
                Toggle("Hiện ghi chú", isOn: $showAllReadingTranslations).font(.caption).fixedSize()
                Button("🔊 Nghe bài") { AppllamaSpeechService.shared.speakUk(String((lesson?.readingBody ?? "").prefix(600))) }.font(.caption).buttonStyle(.bordered)
            }
            ForEach(Array(sentences.enumerated()), id: \.offset) { idx, s in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(idx + 1). \(s.hasSuffix(".") ? s : s + ".")")
                        .font(.system(size: studio.lectureFontPx - 1, weight: .medium))
                        .textSelection(.enabled)
                    if showAllReadingTranslations {
                        Button("Tra nhanh từ đầu câu") {
                            let firstWord = s.split(separator: " ").first.map(String.init) ?? ""
                            studio.openQuickLookup(firstWord)
                        }.font(.caption2).buttonStyle(.bordered)
                    }
                }
                .appllamaSubPanel()
            }
        }
        .appllamaCard()
    }

    private var writingBridgeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Luyện viết ứng dụng & Chuyển sang IELTS Writing Task 1 / Task 2").font(.headline)
            Text("Phần IELTS Writing đã được tách riêng thành Writing Task 1 (có biểu đồ/bản đồ/quy trình ngoại tuyến) và Writing Task 2 cho toàn bộ 360 ngày.")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack {
                Button("Mở Writing Task 1 (Ngày \(curDay)) →") {
                    studio.selectIeltsMode(0)
                    studio.activeTab = IOSEnglishTabId.ielts
                }.buttonStyle(.borderedProminent)
                Button("Mở Writing Task 2 (Ngày \(curDay)) →") {
                    studio.selectIeltsMode(2)
                    studio.activeTab = IOSEnglishTabId.ielts
                }.buttonStyle(.bordered)
            }
        }
        .appllamaCard()
    }
}
