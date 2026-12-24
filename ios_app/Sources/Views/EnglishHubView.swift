import SwiftUI

struct EnglishHubView: View {
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var ai: IndependentAiClient
    let openDictionary: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var mode: Int = 0
    @State private var useFlashcardMode: Bool = false
    @State private var flashcardIndex: Int = 0
    @State private var flashcardFlipped: Bool = false
    @State private var tappedWord: SeedVocabWord?
    @State private var showDictionarySheet: Bool = false

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                switch study.screenState {
                case .skeleton:
                    AppllamaSkeletonCard(rows: 4)
                    AppllamaSkeletonCard(rows: 5)
                case let .error(msg):
                    AppllamaEmptyStateCard(icon: "exclamationmark.triangle", title: "Chưa nạp được học liệu",
                                           detail: msg, ctaTitle: "Thử nạp lại") {
                        Task { await study.loadBundledSeed() }
                    }
                default:
                    StudyActivityChartCard(study: study, pianoTakes: piano.history)
                    dayHeaderBar
                    Picker("Chế độ học", selection: $mode) {
                        Text("Từ vựng").tag(0)
                        Text("Đọc & Nghe").tag(1)
                        Text("Viết & AI").tag(2)
                        Text("Trắc nghiệm").tag(3)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: mode) { _ in AppllamaHaptics.selection() }

                    if mode == 0 {
                        vocabAndSrsSection
                    } else {
                        EnglishPracticeTabsView(mode: mode, isRegular: isRegular, study: study, ai: ai, tappedWord: $tappedWord)
                    }
                }
            }
            .appllamaReadableColumn(isRegular: isRegular, maxWidth: 980)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Tiếng Anh")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    if sizeClass == .regular { openDictionary() } else { showDictionarySheet = true }
                } label: { Label("Từ điển & Báo", systemImage: "character.book.closed") }
            }
        }
        .sheet(item: $tappedWord) { word in
            CambridgeWordSheet(word: word)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showDictionarySheet) {
            NavigationStack {
                DictionaryAndPapersView(study: study)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { showDictionarySheet = false } } }
            }
        }
        .onChange(of: study.progress.currentDay) { _ in
            flashcardIndex = 0; flashcardFlipped = false
        }
    }

    private var dayHeaderBar: some View {
        let maxDay = study.maxEnglishDay
        let milestones: [Int] = maxDay > 360 ? [1, 30, 76, 151, 226, 301, 360, maxDay] : [1, 30, 76, 151, 226, 301, 360]
        let done = study.progress.completedEnglishDays.contains(study.progress.currentDay)
        let dayNav = HStack(spacing: AppllamaTokens.Space.s8) {
            Button { study.selectDay(study.progress.currentDay - 1) } label: { Image(systemName: "chevron.left").frame(width: 34, height: 34) }
                .buttonStyle(.bordered).disabled(study.progress.currentDay <= 1)
            Menu {
                ForEach(milestones, id: \.self) { m in Button("Nhảy tới Ngày \(m)") { study.selectDay(m) } }
            } label: {
                HStack(spacing: 4) { Text("Ngày \(study.progress.currentDay)/\(maxDay)").font(.headline).appllamaTabular(); Image(systemName: "chevron.up.chevron.down").font(.caption) }
            }
            Button { study.selectDay(study.progress.currentDay + 1) } label: { Image(systemName: "chevron.right").frame(width: 34, height: 34) }
                .buttonStyle(.bordered).disabled(study.progress.currentDay >= maxDay)
        }
        let doneBtn = Button { study.markEnglishDayComplete(study.progress.currentDay) } label: {
            Label(done ? "Đã xong" : "Hoàn thành", systemImage: done ? "checkmark.circle.fill" : "checkmark.circle").font(.subheadline.weight(.semibold))
        }.buttonStyle(.borderedProminent).fixedSize()
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { dayNav; Spacer(); doneBtn }
                VStack(alignment: .leading, spacing: 8) { dayNav; doneBtn }
            }
            if let lesson = study.activeEnglishLesson {
                Text(lesson.phaseTitle).font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                Text(lesson.title).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                Text(lesson.goal).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .appllamaCard()
    }

    private var vocabAndSrsSection: some View {
        let words = study.activeDayWords
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Picker("Kiểu học từ", selection: $useFlashcardMode) {
                    Text("Danh sách (\(words.count))").tag(false)
                    Text("Thẻ lật SRS").tag(true)
                }.pickerStyle(.segmented)

                Button {
                    AppllamaSpeechService.shared.speakEnglish(words.map(\.term).joined(separator: ". "))
                } label: { Image(systemName: "speaker.wave.2.fill").frame(width: 34, height: 34) }
                .buttonStyle(.bordered)
                .accessibilityLabel("Đọc toàn bộ từ hôm nay")
            }

            if words.isEmpty {
                AppllamaEmptyStateCard(icon: "text.book.closed", title: "Chưa có danh mục từ", detail: "Chọn ngày học khác trên thanh điều hướng.")
            } else if useFlashcardMode {
                let idx = min(max(0, flashcardIndex), words.count - 1)
                let w = words[idx]
                Button { flashcardFlipped.toggle(); AppllamaHaptics.selection() } label: {
                    VStack(spacing: AppllamaTokens.Space.s12) {
                        Text("Thẻ \(idx + 1)/\(words.count) • \(w.cefr)").font(.caption.weight(.semibold)).foregroundStyle(.secondary).appllamaTabular()
                        Text(w.term).font(.system(.title, design: .serif).weight(.semibold))
                        Text("\(w.ipa) • \(w.pos)").font(.subheadline).foregroundStyle(.secondary)
                        if flashcardFlipped {
                            Divider()
                            Text(w.meaningVi).font(.headline).multilineTextAlignment(.center)
                            Text(w.exampleEn).font(.subheadline).italic().multilineTextAlignment(.center)
                            Text(w.exampleVi).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        } else {
                            Text("Chạm thẻ để lật xem nghĩa & ví dụ").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(AppllamaTokens.Space.s24)
                    .frame(maxWidth: .infinity, minHeight: 200)
                }
                .buttonStyle(AppllamaPressStyle())
                .appllamaCard()

                HStack {
                    Button("Trước") { flashcardIndex = max(0, idx - 1); flashcardFlipped = false }.buttonStyle(.bordered).disabled(idx == 0)
                    Button { AppllamaSpeechService.shared.speakEnglish(w.term) } label: { Label("Nghe", systemImage: "speaker.wave.2") }.buttonStyle(.bordered)
                    Spacer()
                    Button("Đã thuộc") { study.toggleMasteredWord(w.term); flashcardIndex = min(words.count - 1, idx + 1); flashcardFlipped = false }.buttonStyle(.borderedProminent)
                }
            } else {
                LazyVStack(spacing: AppllamaTokens.Space.s12) {
                    ForEach(Array(words.enumerated()), id: \.element.id) { index, w in
                        vocabRowCard(index: index + 1, word: w)
                    }
                }
            }
        }
    }

    private func vocabRowCard(index: Int, word: SeedVocabWord) -> some View {
        let mastered = study.progress.masteredTerms.contains(word.term.lowercased())
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
            HStack(alignment: .top, spacing: AppllamaTokens.Space.s8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("#\(index). \(word.term)").font(.headline).appllamaTabular().fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text(word.ipa).font(.subheadline).foregroundStyle(.secondary)
                        Text(word.cefr).font(.caption2.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 2)
                            .background(AppllamaTokens.Semantic.surfaceSubtle).clipShape(Capsule(style: .continuous))
                    }
                }.layoutPriority(1)
                Spacer(minLength: 4)
                HStack(spacing: 6) {
                    Button { AppllamaSpeechService.shared.speakEnglish(word.term) } label: {
                        Image(systemName: "speaker.wave.2.fill").frame(width: 34, height: 34)
                    }.buttonStyle(.bordered)
                    Button { study.toggleMasteredWord(word.term) } label: {
                        Image(systemName: mastered ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(mastered ? AppllamaTokens.Semantic.positive : .secondary)
                            .frame(width: 34, height: 34)
                    }.buttonStyle(.bordered)
                }.fixedSize()
            }
            Text("\(word.pos) — \(word.meaningVi)").font(.subheadline.weight(.semibold))
            Text(word.detailedExplanation).font(.caption).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(word.exampleEn).font(.caption).italic().textSelection(.enabled)
                Text(word.exampleVi).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
            }.appllamaSubPanel()
        }
        .appllamaCard()
    }
}
