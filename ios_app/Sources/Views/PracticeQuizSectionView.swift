import SwiftUI

struct PracticeQuizSectionView: View {
    let lesson: IOSAlfredLesson
    let isTwoColumnQuiz: Bool
    @ObservedObject var progress: IOSAlfredProgressStore
    @ObservedObject var piano: PianoPracticeEngine
    @State private var revealAll: Bool = false

    var body: some View {
        let quizzes = lesson.quizzes ?? []
        let rightCount = quizzes.filter { progress.quizAnswers[$0.id] == $0.answerIndex }.count
        let cols = isTwoColumnQuiz
            ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
            : [GridItem(.flexible())]

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Bài tập tương tác  ·  Đúng \(rightCount)/\(quizzes.count) câu")
                    .font(PracticeQuietTokens.font(size: 19, weight: .semibold))
                    .foregroundStyle(PracticeQuietTokens.headingInk)
                Spacer()
                Button(revealAll ? "Ẩn đáp án chuẩn" : "Xem đáp án chuẩn") { revealAll.toggle() }
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(PracticeQuietTokens.cardBg).foregroundStyle(PracticeQuietTokens.headingInk)
                    .clipShape(Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                Button("Làm lại bài tập") { progress.resetQuizzes(for: lesson); revealAll = false }
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(PracticeQuietTokens.subtleBg).foregroundStyle(PracticeQuietTokens.headingInk)
                    .clipShape(Capsule(style: .continuous))
            }

            ForEach(Array(quizzes.enumerated()), id: \.element.id) { qi, q in
                let picked = progress.quizAnswers[q.id]
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Câu \(qi + 1). \(q.questionVi)")
                            .font(PracticeQuietTokens.font(size: 15, weight: .semibold))
                            .foregroundStyle(PracticeQuietTokens.headingInk)
                        Spacer()
                        if let tm = q.targetMidi, (21...108).contains(tm) {
                            Button("♪ Nghe cao độ") { piano.emitPreviewSoundOn(note: UInt8(tm), velocity: 90) }
                                .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(PracticeQuietTokens.cardBg).foregroundStyle(PracticeQuietTokens.headingInk)
                                .clipShape(Capsule(style: .continuous))
                        }
                    }

                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(Array(q.options.enumerated()), id: \.offset) { oi, opt in
                            let isSel = picked == oi
                            let isRight = oi == q.answerIndex
                            let bg: Color = isSel ? (isRight ? PracticeQuietTokens.okBg : PracticeQuietTokens.errBg) : (revealAll && isRight ? PracticeQuietTokens.okBg : PracticeQuietTokens.cardBg)
                            let br: Color = isSel ? (isRight ? PracticeQuietTokens.okBorder : PracticeQuietTokens.errBorder) : (revealAll && isRight ? PracticeQuietTokens.okBorder : PracticeQuietTokens.cardBorder)
                            let fg: Color = isSel ? (isRight ? PracticeQuietTokens.okInk : PracticeQuietTokens.errInk) : (revealAll && isRight ? PracticeQuietTokens.okInk : PracticeQuietTokens.bodyInk)
                            let prefix = String(UnicodeScalar(65 + oi)!) + ". "

                            Button {
                                progress.selectQuizAnswer(quizId: q.id, optionIndex: oi)
                                AppllamaHaptics.selection()
                            } label: {
                                Text(prefix + opt)
                                    .font(PracticeQuietTokens.font(size: 14.5, weight: isSel ? .semibold : .regular))
                                    .foregroundStyle(fg)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                                    .padding(.horizontal, 16).padding(.vertical, 13)
                                    .background(bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(br, lineWidth: isSel || (revealAll && isRight) ? 1.5 : 1))
                            }.buttonStyle(.plain)
                        }
                    }

                    if (picked != nil || revealAll), let exp = q.explanationVi, !exp.isEmpty {
                        let ok = picked == q.answerIndex
                        Text((picked != nil ? (ok ? "✓ Chính xác: " : "✗ Giải thích: ") : "Đáp án chuẩn: ") + exp)
                            .font(PracticeQuietTokens.font(size: 14))
                            .foregroundStyle(picked != nil && ok ? PracticeQuietTokens.okInk : PracticeQuietTokens.goldSoftInk)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(picked != nil && ok ? PracticeQuietTokens.okBg : PracticeQuietTokens.goldSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(14)
                .background(PracticeQuietTokens.creamBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
            }
        }
        .padding(20)
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
    }
}
