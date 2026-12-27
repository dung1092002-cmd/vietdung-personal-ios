import SwiftUI

enum IOSQuiz40StepKind {
    case choice(IOSQuiz40ChoiceQuestion)
    case board(IOSQuiz40MatchBoard)
}

/// Choice card (Flip, Cloze, Application) & 5x5 Match Board widgets for the 40-question Quiz player.
struct IOSQuiz40QuestionCardsView: View {
    let step: IOSQuiz40StepKind
    let attempt: IOSQuiz40AttemptRecord
    let isTestMode: Bool
    @Binding var cardFlipped: Bool
    let onSelectChoice: (Int, Int) -> Void
    let onSelectMatch: (Int, String) -> Void

    @State private var selectedLeftPairNum: Int? = nil
    @State private var matchFeedback: String = ""

    var body: some View {
        switch step {
        case let .choice(q):
            choiceQuestionView(q)
        case let .board(b):
            matchBoardView(b)
        }
    }

    private func choiceQuestionView(_ q: IOSQuiz40ChoiceQuestion) -> some View {
        let picked = attempt.choiceAnswers[q.Number]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Câu \(q.Number)/40 · \(q.SubTypeBadgeVi)")
                    .font(.caption.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(EnglishStudioIosTokens.cefrBadgeBg).clipShape(Capsule())
                Spacer()
                if !q.FrontAudioText.isEmpty {
                    Button("🔊 UK") { AppllamaSpeechService.shared.speakUk(q.FrontAudioText) }.font(.caption).buttonStyle(.bordered)
                    Button("🔊 US") { AppllamaSpeechService.shared.speakUs(q.FrontAudioText) }.font(.caption).buttonStyle(.bordered)
                }
            }

            Text(q.PromptText).font(.headline).fixedSize(horizontal: false, vertical: true)
            if !q.SecondaryClue.isEmpty { Text(q.SecondaryClue).font(.caption).foregroundStyle(.secondary) }

            if q.Stage == "FlipCard" {
                Button(cardFlipped ? "Ẩn mặt sau thẻ" : "Lật thẻ xem gợi ý phiên âm & ví dụ") {
                    cardFlipped.toggle()
                }
                .font(.caption.weight(.semibold)).buttonStyle(.bordered)
                if cardFlipped {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(q.BackHeadline)  \(q.BackIpaUk)  \(q.BackIpaUs)").font(.subheadline.weight(.bold))
                        if !isTestMode { Text(q.BackMeaningVi).font(.caption) }
                        Text(q.BackExampleEn).font(.caption.italic())
                    }.appllamaSubPanel()
                }
            }

            ForEach(Array(q.Options.enumerated()), id: \.offset) { oIdx, opt in
                let isSel = picked == oIdx
                Button {
                    onSelectChoice(q.Number, oIdx)
                } label: {
                    HStack {
                        Image(systemName: isSel ? "checkmark.circle.fill" : "circle")
                        Text(opt).font(.subheadline).multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(10)
                    .background(isSel ? EnglishStudioIosTokens.softSelectionBg : AppllamaTokens.Semantic.surfaceSubtle)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if !isTestMode, let p = picked {
                let ok = p == q.CorrectIndex
                let exp = p < q.OptionExplanationsVi.count ? q.OptionExplanationsVi[p] : ""
                Text(ok ? "✓ Chính xác! \(exp)" : "✕ Chưa đúng. \(exp)")
                    .font(.caption)
                    .foregroundStyle(ok ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.warning)
                    .appllamaSubPanel()
            }
        }
        .appllamaCard()
    }

    private func matchBoardView(_ board: IOSQuiz40MatchBoard) -> some View {
        let rightOptions = board.Pairs.map(\.RightText).sorted()
        return VStack(alignment: .leading, spacing: 10) {
            Text("Câu \(board.StartNumber)–\(board.EndNumber) · \(board.InstructionVi)").font(.headline)
            Text("Chạm 1 vế bên trái rồi chạm vế tương ứng bên phải để nối cặp.").font(.caption).foregroundStyle(.secondary)

            ForEach(board.Pairs) { pair in
                let matchedRight = attempt.matchedPairs[pair.Number]
                let activeLeft = selectedLeftPairNum == pair.Number
                Button {
                    selectedLeftPairNum = pair.Number
                    matchFeedback = ""
                } label: {
                    HStack {
                        Text("#\(pair.Number). \(pair.LeftText)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(matchedRight ?? "Chọn để nối →").font(.caption)
                            .foregroundStyle(matchedRight != nil ? AppllamaTokens.Semantic.positive : .secondary)
                    }
                    .padding(9)
                    .background(activeLeft ? EnglishStudioIosTokens.warmBannerBg : AppllamaTokens.Semantic.surfaceSubtle)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            Divider()
            ForEach(rightOptions, id: \.self) { rTxt in
                Button {
                    guard let leftNum = selectedLeftPairNum,
                          let pair = board.Pairs.first(where: { $0.Number == leftNum }) else { return }
                    if isTestMode || pair.RightText == rTxt {
                        onSelectMatch(leftNum, rTxt)
                        selectedLeftPairNum = nil
                        matchFeedback = isTestMode ? "Đã ghi nhận nối câu #\(leftNum)." : "✓ Nối đúng! \(pair.ExplanationVi)"
                    } else {
                        matchFeedback = "✕ Chưa khớp: \(pair.ConflictHintVi)"
                    }
                } label: {
                    Text(rTxt).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).padding(9)
                        .background(AppllamaTokens.Semantic.surfaceSubtle).clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            if !matchFeedback.isEmpty { Text(matchFeedback).font(.caption).foregroundStyle(EnglishStudioIosTokens.navyPrimary) }
        }
        .appllamaCard()
    }
}
