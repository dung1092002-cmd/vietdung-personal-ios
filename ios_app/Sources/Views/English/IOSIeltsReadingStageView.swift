import SwiftUI

/// 2-Column IELTS Reading Study/Exam Split Stage with DeadlineUtc timer and non-overwriting history.
struct IOSIeltsReadingStageView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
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
                Button("← Kho đề Reading") { studio.activeReadingTest = nil }.buttonStyle(.bordered)
                if test.Passages.count > 1 {
                    Picker("Passage", selection: $passageIndex) {
                        ForEach(0..<test.Passages.count, id: \.self) { i in Text("Passage \(i + 1)").tag(i) }
                    }.pickerStyle(.segmented).frame(maxWidth: 260)
                }
                Spacer()
                if sess.isExamMode, let dl = sess.deadlineEpoch, !sess.isSubmitted {
                    let rem = max(0, Int(dl - nowEpoch))
                    Text(String(format: "⏱ %02d:%02d", rem / 60, rem % 60)).font(.subheadline.monospacedDigit().weight(.bold))
                } else {
                    Toggle("Dịch đoạn", isOn: $showParagraphVi).font(.caption).fixedSize()
                }
                if !sess.isSubmitted {
                    Button("Nộp bài") { submitReading() }.buttonStyle(.borderedProminent)
                }
            }
            .appllamaCard(padding: 10)

            if isRegular {
                HStack(alignment: .top, spacing: 14) {
                    ScrollView { passageColumn(passage: passage, submitted: sess.isSubmitted) }.frame(maxWidth: .infinity)
                    ScrollView { questionsColumn(passage: passage, sess: sess) }.frame(maxWidth: .infinity)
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
            Text(passage.TitleEn).font(.title3.weight(.bold))
            Text(passage.SubtitleVi).font(.caption).foregroundStyle(.secondary)
            ForEach(passage.Paragraphs, id: \.Label) { para in
                VStack(alignment: .leading, spacing: 4) {
                    Text("[\(para.Label)] \(para.TextEn)")
                        .font(.system(size: studio.lectureFontPx - 1))
                        .lineSpacing(4)
                        .textSelection(.enabled)
                    if (showParagraphVi || submitted) && !para.TranslationVi.isEmpty {
                        Text(para.TranslationVi).font(.caption).foregroundStyle(.secondary)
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
                    Text("Câu \(q.Number). \(q.PromptEn)").font(.subheadline.weight(.semibold))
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
                                    Text(opt).font(.caption).multilineTextAlignment(.leading)
                                    Spacer()
                                }.padding(6)
                            }.buttonStyle(.plain)
                        }
                    } else if ["TrueFalseNotGiven", "YesNoNotGiven"].contains(q.QuestionType) {
                        let choices = q.QuestionType == "YesNoNotGiven" ? ["YES", "NO", "NOT GIVEN"] : ["TRUE", "FALSE", "NOT GIVEN"]
                        HStack {
                            ForEach(choices, id: \.self) { ch in
                                Button(ch) { if !sess.isSubmitted { setAnswer(qNum: q.Number, val: ch) } }
                                    .font(.caption.weight(.semibold))
                                    .buttonStyle(.borderedProminent)
                                    .tint(curAns == ch ? EnglishStudioIosTokens.navyPrimary : Color.secondary.opacity(0.35))
                            }
                        }
                    } else {
                        TextField("Nhập đáp án...", text: Binding(
                            get: { curAns },
                            set: { if !sess.isSubmitted { setAnswer(qNum: q.Number, val: $0) } }
                        ))
                        .textFieldStyle(.roundedBorder).font(.subheadline)
                    }
                    if sess.isSubmitted || (!sess.isExamMode && !curAns.isEmpty) {
                        let ok = IOSIeltsReadingCatalog.isQuestionCorrect(q, userRaw: curAns)
                        Text(ok ? "✓ Chính xác (\(q.EvidenceParagraph ?? ""))" : "Đáp án: \(q.AcceptedAnswers.joined(separator: " / ")) · \(q.ExplanationVi ?? "")")
                            .font(.caption)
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
