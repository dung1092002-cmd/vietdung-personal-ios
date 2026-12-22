import SwiftUI

struct EnglishPracticeTabsView: View {
    let mode: Int
    let isRegular: Bool
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient
    @Binding var tappedWord: SeedVocabWord?

    @State private var showVietnameseTranslation: Bool = true
    @State private var quickWordInput: String = ""
    @State private var essayDraft: String = ""
    @State private var quizAnswers: [Int: String] = [:]

    var body: some View {
        Group {
            switch mode {
            case 1: readingAndListeningSection
            case 2: writingAndAiSection
            default: quizSection
            }
        }
        .onAppear { syncEssay() }
        .onChange(of: study.progress.currentDay) { _ in quizAnswers.removeAll(); syncEssay() }
    }

    private func syncEssay() {
        essayDraft = study.progress.savedEssays[study.progress.currentDay] ?? ""
    }

    @ViewBuilder
    private var readingAndListeningSection: some View {
        if let lesson = study.activeEnglishLesson {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                Toggle("Hiện giải thích & lý thuyết tiếng Việt", isOn: $showVietnameseTranslation)
                    .font(.subheadline.weight(.semibold))
                    .appllamaCard()

                HStack(spacing: 8) {
                    TextField("Gõ từ tiếng Anh bất kỳ để dịch nhanh + IPA...", text: $quickWordInput)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { triggerQuickLookup() }
                    Button("Dịch") { triggerQuickLookup() }.buttonStyle(.borderedProminent).fixedSize()
                }

                if isRegular && showVietnameseTranslation {
                    HStack(alignment: .top, spacing: AppllamaTokens.Space.s16) {
                        readingPassageBox(lesson: lesson)
                        theoryAndListeningBox(lesson: lesson)
                    }
                } else {
                    readingPassageBox(lesson: lesson)
                    if showVietnameseTranslation { theoryAndListeningBox(lesson: lesson) }
                }

                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
                    Label("Từ mới & Từ khó trong bài (chạm để mở thẻ phiên âm Cambridge)", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                        ForEach(study.activeDayWords) { w in
                            Button {
                                AppllamaHaptics.selection(); tappedWord = w
                            } label: {
                                HStack {
                                    Text(w.term).font(.caption.weight(.semibold)).lineLimit(1)
                                    Spacer(minLength: 2)
                                    Image(systemName: "info.circle").font(.caption2)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 8)
                                .background(AppllamaTokens.Semantic.surfaceSubtle)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .appllamaCard()
            }
        }
    }

    private func triggerQuickLookup() {
        if let hit = study.lookupTappedToken(quickWordInput) {
            AppllamaHaptics.lightImpact(); tappedWord = hit
        }
    }

    private func readingPassageBox(lesson: SeedEnglishLesson) -> some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
            HStack {
                Label("Bài đọc Cambridge", systemImage: "doc.text")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                Spacer()
                Button { AppllamaSpeechService.shared.speakEnglish(String(lesson.readingBody.prefix(600))) } label: {
                    Label("Nghe bài", systemImage: "speaker.wave.2")
                }.font(.caption).buttonStyle(.bordered)
            }
            Text(lesson.readingTitle).font(.headline)
            Text(lesson.readingBody).font(.subheadline).lineSpacing(4).textSelection(.enabled)
        }
        .appllamaCard()
    }

    private func theoryAndListeningBox(lesson: SeedEnglishLesson) -> some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Trọng tâm ngữ pháp & Chiến thuật dịch", systemImage: "lightbulb")
                .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
            Text(lesson.theory).font(.subheadline).lineSpacing(3).textSelection(.enabled)
            Divider()
            HStack {
                Text(lesson.listeningTitle).font(.subheadline.weight(.semibold))
                Spacer()
                Button { AppllamaSpeechService.shared.speakEnglish(String(lesson.listeningTranscript.prefix(600))) } label: {
                    Image(systemName: "headphones")
                }.buttonStyle(.bordered)
            }
            Text(lesson.listeningTranscript).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
        .appllamaCard()
    }

    private var writingAndAiSection: some View {
        let lesson = study.activeEnglishLesson
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Text(lesson?.practicePrompt ?? "Viết đoạn luận học thuật ứng dụng từ vựng trong ngày.").font(.subheadline.weight(.semibold))
            TextEditor(text: $essayDraft)
                .frame(minHeight: 160)
                .padding(8)
                .background(AppllamaTokens.Semantic.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: AppllamaTokens.Radius.control, style: .continuous))
                .onChange(of: essayDraft) { study.saveEssayDraft(day: study.progress.currentDay, text: $0) }

            HStack {
                Button {
                    let fallback = lesson?.modelAnswer ?? "Hãy đối chiếu cấu trúc 4 đoạn Cambridge Band 7.5."
                    ai.evaluateStudyWork(
                        cacheKey: "en-day-\(study.progress.currentDay)",
                        systemRole: "Bạn là giám khảo IELTS Academic. Chấm điểm 4 tiêu chí, sửa lỗi câu và gợi ý nâng cấp Band 7.0+ bằng tiếng Việt rõ ràng.",
                        userPrompt: "Đề bài: \(lesson?.practicePrompt ?? "")\nBài làm:\n\(essayDraft)",
                        offlineFallback: fallback)
                } label: {
                    Label(ai.isRequesting ? "Đang chấm..." : "Chấm bài với AI / Xem mẫu", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent).disabled(ai.isRequesting)

                if ai.isRequesting { Button("Hủy") { ai.cancelActive() }.buttonStyle(.bordered) }
            }
            Text(ai.statusNote).font(.caption).foregroundStyle(.secondary)
            if !ai.latestFeedback.isEmpty {
                Text(ai.latestFeedback).font(.subheadline).textSelection(.enabled).appllamaSubPanel()
            } else if let model = lesson?.modelAnswer {
                DisclosureGroup("Bài luận mẫu Offline Band 7.5") {
                    Text(model).font(.subheadline).padding(.top, 6).textSelection(.enabled)
                }
            }
        }
        .appllamaCard()
    }

    private var quizSection: some View {
        let quizzes = study.activeEnglishLesson?.quizzes ?? []
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            ForEach(Array(quizzes.enumerated()), id: \.offset) { idx, q in
                VStack(alignment: .leading, spacing: 8) {
                    Text(q.q).font(.subheadline.weight(.semibold))
                    ForEach(q.opts, id: \.self) { opt in
                        let prefix = String(opt.prefix(1))
                        let picked = quizAnswers[idx] == prefix
                        Button { quizAnswers[idx] = prefix; AppllamaHaptics.selection() } label: {
                            HStack {
                                Image(systemName: picked ? "largecircle.fill.circle" : "circle")
                                Text(opt).font(.subheadline).multilineTextAlignment(.leading)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain).padding(8)
                        .background(picked ? AppllamaTokens.Semantic.surfaceSubtle : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    if let chosen = quizAnswers[idx] {
                        Text(chosen == q.ans ? "Chính xác • \(q.exp)" : "Đáp án đúng: \(q.ans) • \(q.exp)")
                            .font(.caption)
                            .foregroundStyle(chosen == q.ans ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.warning)
                    }
                }
                .appllamaCard()
            }
        }
    }
}

struct CambridgeWordSheet: View {
    let word: SeedVocabWord
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(word.term).font(.system(.title, design: .serif).weight(.bold))
                            Text("\(word.ipa)  •  \(word.pos)  •  \(word.cefr)").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { AppllamaSpeechService.shared.speakEnglish(word.term) } label: {
                            Label("Phát âm", systemImage: "speaker.wave.2.fill")
                        }.buttonStyle(.borderedProminent)
                    }
                    Divider()
                    Text(word.meaningVi).font(.headline)
                    Text(word.detailedExplanation).font(.subheadline).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(word.exampleEn).font(.subheadline).italic().textSelection(.enabled)
                        Text(word.exampleVi).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
                    }.appllamaSubPanel()
                }
                .padding(AppllamaTokens.Space.s24)
            }
            .navigationTitle("Từ điển Cambridge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } } }
        }
    }
}
