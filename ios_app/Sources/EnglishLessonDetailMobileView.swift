import SwiftUI

/// Full Daily English Lesson & Quiz Practice Views for iPhone & iPad (360 Days Offline).
/// Restores all missing English sections (Grammar Theory, Reading Passage, Listening Transcript,
/// Interactive Multiple-Choice Quizzes & Writing/Speaking Model Answers) with collision-free cards.
struct EnglishLessonLectureSubView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    let lesson: SeedEnglishLesson

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // 1. Header Card + Lesson Completion
                VStack(alignment: .leading, spacing: 8) {
                    if let phase = lesson.phaseTitle, !phase.isEmpty {
                        Text(phase)
                            .font(.caption.bold())
                            .foregroundColor(.orange)
                    }
                    Text("Ngày \(lesson.day) — \(lesson.title)")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("🎯 Mục tiêu: \(lesson.goal)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    let isDone = appState.vault.completedLessons.contains(lesson.id)
                    HStack(spacing: 10) {
                        Button {
                            appState.toggleLessonCompleted(lesson.id)
                        } label: {
                            Label(isDone ? "Đã xong bài này" : "Đánh dấu xong",
                                  systemImage: isDone ? "checkmark.circle.fill" : "circle")
                                .font(.caption.bold())
                                .lineLimit(1)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(isDone ? .green : .blue)
                        .fixedSize(horizontal: true, vertical: false)

                        if let tag = lesson.standardTag, !tag.isEmpty {
                            Text(tag)
                                .font(.caption2.bold())
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Color.blue.opacity(0.15))
                                .cornerRadius(6)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)

                // 2. Grammar & Strategy Theory
                if !lesson.theory.isEmpty {
                    lessonSectionCard(
                        badge: "📘 NGỮ PHÁP & LÝ THUYẾT TRỌNG TÂM",
                        badgeColor: .blue,
                        title: nil,
                        content: lesson.theory,
                        speakText: nil
                    )
                }

                // 3. Cambridge Academic Reading Passage
                if let rBody = lesson.readingBody, !rBody.isEmpty {
                    lessonSectionCard(
                        badge: "📖 BÀI ĐỌC HỌC THUẬT (READING)",
                        badgeColor: .indigo,
                        title: lesson.readingTitle,
                        content: rBody,
                        speakText: rBody
                    )
                }

                // 4. Listening Dialogue / Transcript
                if let lBody = lesson.listeningTranscript, !lBody.isEmpty {
                    lessonSectionCard(
                        badge: "🎧 HỘI THOẠI & BÀI NGHE (LISTENING)",
                        badgeColor: .teal,
                        title: lesson.listeningTitle,
                        content: lBody,
                        speakText: lBody
                    )
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 20)
        }
    }

    private func lessonSectionCard(
        badge: String,
        badgeColor: Color,
        title: String?,
        content: String,
        speakText: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(badge)
                    .font(.caption.bold())
                    .foregroundColor(badgeColor)
                Spacer(minLength: 6)
                if let spk = speakText, !spk.isEmpty {
                    Button {
                        audio.speakEnglish(spk)
                    } label: {
                        Label("Nghe bài", systemImage: "speaker.wave.2.fill")
                            .font(.caption.bold())
                            .lineLimit(1)
                    }
                    .buttonStyle(.borderedProminent)
                    .fixedSize(horizontal: true, vertical: false)
                }
            }

            if let t = title, !t.isEmpty {
                Text(t)
                    .font(.subheadline.bold())
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(content.replacingOccurrences(of: "\r\n", with: "\n"))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }
}

struct EnglishQuizAndPracticeSubView: View {
    let lesson: SeedEnglishLesson
    @State private var selectedAnswers: [Int: Int] = [:]
    @State private var graded: Bool = false
    @State private var showModelEssay: Bool = false

    private var quizzes: [SeedQuizItem] { lesson.quizzes ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !quizzes.isEmpty {
                    HStack {
                        Text("TRẮC NGHIỆM (\(quizzes.count) CÂU)")
                            .font(.caption.bold())
                            .foregroundColor(.orange)
                        Spacer()
                        Button(graded ? "Làm lại" : "Chấm điểm") {
                            if graded { selectedAnswers.removeAll(); graded = false }
                            else { graded = true }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(graded ? .orange : .green)
                        .font(.caption.bold())
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 4)

                    ForEach(Array(quizzes.enumerated()), id: \.offset) { qIdx, q in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Câu \(qIdx + 1): \(q.q)")
                                .font(.subheadline.bold())
                                .fixedSize(horizontal: false, vertical: true)

                            ForEach(Array(q.opts.enumerated()), id: \.offset) { oIdx, opt in
                                let isPicked = selectedAnswers[qIdx] == oIdx
                                Button {
                                    selectedAnswers[qIdx] = oIdx
                                } label: {
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: isPicked ? "largecircle.fill.circle" : "circle")
                                            .foregroundColor(isPicked ? .blue : .secondary)
                                        Text(opt)
                                            .font(.subheadline)
                                            .foregroundColor(.primary)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(8)
                                    .background(isPicked ? Color.blue.opacity(0.14) : Color(.tertiarySystemBackground))
                                    .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }

                            if graded {
                                Text("✓ Đáp án: \(q.ans) — \(q.exp)")
                                    .font(.caption)
                                    .foregroundColor(.green)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                    }
                }

                if let prompt = lesson.practicePrompt, !prompt.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("✍ LUYỆN VIẾT & NÓI HỌC THUẬT")
                            .font(.caption.bold()).foregroundColor(.purple)
                        Text(prompt)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)

                        if let model = lesson.modelAnswer, !model.isEmpty {
                            Button(showModelEssay ? "Ẩn bài giải mẫu" : "Xem bài giải mẫu chuẩn") {
                                showModelEssay.toggle()
                            }
                            .buttonStyle(.bordered)
                            .font(.caption.bold())

                            if showModelEssay {
                                Divider()
                                Text(model.replacingOccurrences(of: "\r\n", with: "\n"))
                                    .font(.caption)
                                    .foregroundColor(.green)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 20)
        }
    }
}
