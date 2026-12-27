import SwiftUI

/// 2-Column IELTS Reading Study/Exam Split Stage with live Aa scaling, DeadlineUtc timer and non-overwriting history.
struct IOSIeltsReadingStageView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let test: IOSReadingTestItem
    let isExamMode: Bool
    let isRegular: Bool

    @State private var passageIndex: Int = 0
    @State private var showParagraphVi: Bool = false
    @State private var nowEpoch: Double = Date().timeIntervalSince1970
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var sessionKey: String { "\(test.TestId)__\(isExamMode ? "EXAM" : "STUDY")" }

    var body: some View {
        let sess = studio.readingState.activeSessions[sessionKey] ?? IOSReadingInFlightSession(testId: test.TestId, isExamMode: isExamMode)
        let pIdx = min(max(0, passageIndex), max(0, test.Passages.count - 1))
        let passage = test.Passages[pIdx]

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("← Kho đề Reading") { studio.activeReadingTest = nil }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                if test.Passages.count > 1 {
                    Picker("Passage", selection: $passageIndex) {
                        ForEach(0..<test.Passages.count, id: \.self) { i in Text("Passage \(i + 1)").tag(i) }
                    }.pickerStyle(.segmented).frame(maxWidth: 260)
                }
                Spacer()
                if sess.isExamMode, let dl = sess.deadlineEpoch, !sess.isSubmitted {
                    let rem = max(0, Int(dl - nowEpoch))
                    Text(String(format: "⏱ %02d:%02d", rem / 60, rem % 60))
                        .font(fontScale.font(.subbody, weight: .bold, monospaced: true))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                } else {
                    Toggle("Dịch đoạn", isOn: $showParagraphVi).font(fontScale.font(.meta)).fixedSize()
                }
                if !sess.isSubmitted {
                    Button("Nộp bài") { submitReading() }.font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                }
            }
            .appllamaCard(padding: 10)

            if isRegular && fontScale.basePx <= 20 {
                HStack(alignment: .top, spacing: 14) {
                    passageColumn(passage: passage, submitted: sess.isSubmitted).frame(maxWidth: .infinity)
                    questionsColumn(passage: passage, sess: sess).frame(maxWidth: .infinity)
                }
            } else {
                passageColumn(passage: passage, submitted: sess.isSubmitted)
                questionsColumn(passage: passage, sess: sess)
            }
        }
        .onReceive(timer) { dt in
            nowEpoch = dt.timeIntervalSince1970
            guard var s = studio.readingState.activeSessions[sessionKey],
                  s.isExamMode, !s.isSubmitted, let dl = s.deadlineEpoch, nowEpoch >= dl else { return }
            s.isSubmitted = true
            studio.readingState.activeSessions[sessionKey] = s
            recordSubmission(sess: s)
        }
    }

    private func passageColumn(passage: IOSReadingPassage, submitted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(passage.TitleEn).font(fontScale.font(.sectionTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text(passage.SubtitleVi).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            ForEach(passage.Paragraphs, id: \.Label) { para in
                VStack(alignment: .leading, spacing: 4) {
                    Text("[\(para.Label)] \(para.TextEn)")
                        .font(fontScale.font(.body))
                        .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                        .lineSpacing(4)
                        .textSelection(.enabled)
                    if (showParagraphVi || submitted) && !para.TranslationVi.isEmpty {
                        Text(para.TranslationVi)
                            .font(fontScale.font(.subbody))
                            .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    }
                }
                .appllamaSubPanel()
            }
        }
        .appllamaCard()
    }

    private func questionsColumn(passage: IOSReadingPassage, sess: IOSReadingInFlightSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(passage.Questions) { q in
                let curAns = sess.answers[q.Number] ?? ""
                VStack(alignment: .leading, spacing: 6) {
                    Text("Câu \(q.Number). \(q.PromptEn)")
                        .font(fontScale.font(.subbody, weight: .semibold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if let opts = q.Options, !opts.isEmpty {
                        ForEach(opts, id: \.self) { opt in
                            let token = String(opt.split(separator: " ").first ?? Substring(opt)).replacingOccurrences(of: ".", with: "")
                            let picked = curAns == token || curAns == opt
                            Button {
                                guard !sess.isSubmitted else { return }
                                setAnswer(qNum: q.Number, val: token)
                            } label: {
                                HStack {
                                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(picked ? EnglishStudioIosTokens.selectedRowBorder : EnglishStudioIosTokens.mutedInk)
                                    Text(opt)
                                        .font(fontScale.font(.subbody))
                                        .foregroundStyle(picked ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.bodyInk)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                }
                                .padding(8)
                                .background(picked ? EnglishStudioIosTokens.selectedRowBg : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(picked ? EnglishStudioIosTokens.selectedRowBorder : Color.clear, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    } else if ["TrueFalseNotGiven", "YesNoNotGiven"].contains(q.QuestionType) {
                        let choices = q.QuestionType == "YesNoNotGiven" ? ["YES", "NO", "NOT GIVEN"] : ["TRUE", "FALSE", "NOT GIVEN"]
                        HStack(spacing: 6) {
                            ForEach(choices, id: \.self) { ch in
                                let sel = curAns == ch
                                Button {
                                    if !sess.isSubmitted { setAnswer(qNum: q.Number, val: ch) }
                                } label: {
                                    Text(ch)
                                        .font(fontScale.font(.meta, weight: sel ? .bold : .semibold))
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(sel ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
                                        .foregroundStyle(sel ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        TextField("Nhập đáp án...", text: Binding(
                            get: { curAns },
                            set: { if !sess.isSubmitted { setAnswer(qNum: q.Number, val: $0) } }
                        ))
                        .font(fontScale.font(.subbody))
                        .padding(8)
                        .background(EnglishStudioIosTokens.inputFieldBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnglishStudioIosTokens.inputFieldBorder, lineWidth: 1))
                    }
                    if sess.isSubmitted || (!sess.isExamMode && !curAns.isEmpty) {
                        let ok = IOSIeltsReadingCatalog.isQuestionCorrect(q, userRaw: curAns)
                        Text(ok ? "✓ Chính xác (\(q.EvidenceParagraph ?? ""))" : "Đáp án: \(q.AcceptedAnswers.joined(separator: " / ")) · \(q.ExplanationVi ?? "")")
                            .font(fontScale.font(.meta))
                            .foregroundStyle(ok ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.warning)
                    }
                }
                .appllamaCard(padding: 12)
            }
        }
    }

    private func setAnswer(qNum: Int, val: String) {
        var sess = studio.readingState.activeSessions[sessionKey] ?? IOSReadingInFlightSession(testId: test.TestId, isExamMode: isExamMode)
        sess.answers[qNum] = val
        studio.readingState.activeSessions[sessionKey] = sess
        studio.saveReadingState()
    }

    private func submitReading() {
        var sess = studio.readingState.activeSessions[sessionKey] ?? IOSReadingInFlightSession(testId: test.TestId, isExamMode: isExamMode)
        guard !sess.isSubmitted else { return }
        sess.isSubmitted = true
        studio.readingState.activeSessions[sessionKey] = sess
        recordSubmission(sess: sess)
    }

    private func recordSubmission(sess: IOSReadingInFlightSession) {
        let allQs = test.Passages.flatMap(\.Questions)
        let score = allQs.filter { IOSIeltsReadingCatalog.isQuestionCorrect($0, userRaw: sess.answers[$0.Number] ?? "") }.count
        let fmt = ISO8601DateFormatter().string(from: Date())
        studio.readingState.history.insert(IOSReadingAttemptHistoryEntry(
            id: UUID().uuidString, testId: test.TestId, title: test.Title,
            mode: sess.isExamMode ? "Thi thử" : "Chế độ Học", score: score, total: allQs.count, submittedIso: fmt
        ), at: 0)
        studio.saveReadingState()
        AppllamaHaptics.success()
    }
}
