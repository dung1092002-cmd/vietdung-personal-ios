import SwiftUI

/// Interactive 40-question 4-stage player shell (1-10 Flip, 11-20 Match Pairs, 21-30 Cloze, 31-40 Application) with Aa control.
struct IOSQuiz40InteractiveView: View {
    let deck: IOSQuiz40Deck
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    @Environment(\.dismiss) private var dismiss

    @State private var isTestMode: Bool = false
    @State private var showOverview: Bool = true
    @State private var stepIndex: Int = 0
    @State private var cardFlipped: Bool = false

    private var attemptKey: String { "\(deck.DeckId)__\(isTestMode ? "TEST" : "PRAC")" }
    private var attempt: IOSQuiz40AttemptRecord {
        studio.quiz40State.attempts[attemptKey] ?? IOSQuiz40AttemptRecord(deckId: deck.DeckId, isTestMode: isTestMode)
    }

    private var orderedSteps: [IOSQuiz40StepKind] {
        let flips = deck.ChoiceQuestions.filter { $0.Stage == "FlipCard" }.sorted { $0.Number < $1.Number }.map(IOSQuiz40StepKind.choice)
        let boards = deck.MatchBoards.sorted { $0.BoardIndex < $1.BoardIndex }.map(IOSQuiz40StepKind.board)
        let clozes = deck.ChoiceQuestions.filter { $0.Stage == "ClozeChoice" }.sorted { $0.Number < $1.Number }.map(IOSQuiz40StepKind.choice)
        let apps = deck.ChoiceQuestions.filter { $0.Stage == "ApplicationChoice" }.sorted { $0.Number < $1.Number }.map(IOSQuiz40StepKind.choice)
        return flips + boards + clozes + apps
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if showOverview {
                        overviewCard
                    } else if attempt.isSubmitted {
                        resultSummaryCard
                    } else {
                        activeStepPlayer
                    }
                }
                .padding()
            }
            .background(AppllamaTokens.Semantic.canvas)
            .navigationTitle(deck.Title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    IOSEnglishAaControlView()
                }
            }
        }
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(deck.Title)
                .font(fontScale.font(.sectionTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text(deck.Subtitle)
                .font(fontScale.font(.subbody))
                .foregroundStyle(EnglishStudioIosTokens.mutedInk)

            Picker("Chế độ làm bài", selection: $isTestMode) {
                Text("Luyện tập (giải thích ngay)").tag(false)
                Text("Kiểm tra 40 câu (chấm cuối bài)").tag(true)
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 8) {
                stageRow("Chặng 1 (Câu 1–10)", "Lật thẻ đoán từ / cấu trúc kèm IPA UK–US")
                stageRow("Chặng 2 (Câu 11–20)", "2 bảng nối cặp 5×5 có gợi ý phân biệt")
                stageRow("Chặng 3 (Câu 21–30)", "Điền từ / dạng ngữ pháp đúng vào câu")
                stageRow("Chặng 4 (Câu 31–40)", "Vận dụng thực tế, tìm lỗi & biến đổi câu")
            }
            .appllamaSubPanel()

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { startQuizButtons }
                VStack(alignment: .leading, spacing: 8) { startQuizButtons }
            }
        }
        .appllamaCard()
    }

    @ViewBuilder
    private var startQuizButtons: some View {
        Button("Bắt đầu / Tiếp tục (\(answeredCount)/40 câu)") {
            stepIndex = min(max(0, attempt.currentStep), max(0, orderedSteps.count - 1))
            cardFlipped = false
            showOverview = false
        }
        .font(fontScale.font(.subbody, weight: .bold))
        .buttonStyle(.borderedProminent)

        Button("Làm mới từ đầu") {
            studio.quiz40State.attempts[attemptKey] = IOSQuiz40AttemptRecord(deckId: deck.DeckId, isTestMode: isTestMode)
            studio.saveQuiz40State()
            stepIndex = 0; cardFlipped = false; showOverview = false
        }
        .font(fontScale.font(.subbody))
        .buttonStyle(.bordered)
    }

    private func stageRow(_ title: String, _ desc: String) -> some View {
        HStack(alignment: .top) {
            Text(title).font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            Spacer()
            Text(desc).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk).multilineTextAlignment(.trailing)
        }
    }

    @ViewBuilder
    private var activeStepPlayer: some View {
        let steps = orderedSteps
        let idx = min(max(0, stepIndex), max(0, steps.count - 1))
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("4 Chặng") { showOverview = true }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                Spacer()
                Text("Bước \(idx + 1)/\(steps.count)  ·  Đã trả lời \(answeredCount)/40")
                    .font(fontScale.font(.meta, weight: .semibold, monospaced: true))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                Spacer()
                Button("Nộp 40 câu") { submitAttempt() }.font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
            }

            IOSQuiz40QuestionCardsView(
                step: steps[idx], attempt: attempt, isTestMode: isTestMode,
                cardFlipped: $cardFlipped, onSelectChoice: saveChoice, onSelectMatch: saveMatch
            )

            HStack {
                Button("← Trước") { moveStep(idx - 1) }.font(fontScale.font(.subbody)).buttonStyle(.bordered).disabled(idx <= 0)
                Spacer()
                if idx < steps.count - 1 {
                    Button("Tiếp theo →") { moveStep(idx + 1) }.font(fontScale.font(.subbody, weight: .bold)).buttonStyle(.borderedProminent)
                } else {
                    Button("Hoàn tất & Chấm điểm 40 câu") { submitAttempt() }.font(fontScale.font(.subbody, weight: .bold)).buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var resultSummaryCard: some View {
        let score = computeTotalScore()
        return VStack(alignment: .leading, spacing: 12) {
            Text("Kết quả: \(score) / 40 câu đúng (\(Int((Double(score) / 40.0 * 100).rounded()))%)")
                .font(fontScale.font(.heroWord, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
            Button("Làm lại bộ 40 câu này") {
                studio.quiz40State.attempts[attemptKey] = IOSQuiz40AttemptRecord(deckId: deck.DeckId, isTestMode: isTestMode)
                studio.saveQuiz40State()
                stepIndex = 0
            }
            .font(fontScale.font(.subbody, weight: .bold))
            .buttonStyle(.borderedProminent)
        }
        .appllamaCard()
    }

    private var answeredCount: Int { attempt.choiceAnswers.count + attempt.matchedPairs.count }

    private func moveStep(_ next: Int) {
        var rec = attempt; rec.currentStep = next
        studio.quiz40State.attempts[attemptKey] = rec
        studio.saveQuiz40State()
        stepIndex = next; cardFlipped = false
    }

    private func saveChoice(_ qNum: Int, _ optIdx: Int) {
        var rec = attempt; rec.choiceAnswers[qNum] = optIdx; rec.currentStep = stepIndex
        studio.quiz40State.attempts[attemptKey] = rec
        studio.saveQuiz40State()
    }

    private func saveMatch(_ pNum: Int, _ rightTxt: String) {
        var rec = attempt; rec.matchedPairs[pNum] = rightTxt; rec.currentStep = stepIndex
        studio.quiz40State.attempts[attemptKey] = rec
        studio.saveQuiz40State()
    }

    private func computeTotalScore() -> Int {
        let cScore = deck.ChoiceQuestions.filter { attempt.choiceAnswers[$0.Number] == $0.CorrectIndex }.count
        let mScore = deck.MatchBoards.flatMap(\.Pairs).filter { attempt.matchedPairs[$0.Number] == $0.RightText }.count
        return cScore + mScore
    }

    private func submitAttempt() {
        var rec = attempt
        rec.isSubmitted = true
        rec.bestScore = max(rec.bestScore, computeTotalScore())
        studio.quiz40State.attempts[attemptKey] = rec
        studio.saveQuiz40State()
        AppllamaHaptics.success()
    }
}
