import SwiftUI

/// Full-bleed Quiet Luxury 5-Tab English Hub on iPadOS & iOS: Tổng quan | Bài học | Từ vựng | Từ điển | IELTS.
struct EnglishHubView: View {
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var ai: IndependentAiClient
    let openDictionary: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @StateObject private var studio = IOSEnglishStudioCoordinator()
    @State private var quickSearchText: String = ""
    @State private var aiQuestion: String = ""

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                topFiveTabHeader(isRegular: isRegular)

                switch study.screenState {
                case .skeleton:
                    AppllamaSkeletonCard(rows: 4)
                    AppllamaSkeletonCard(rows: 5)
                case let .error(msg):
                    AppllamaEmptyStateCard(
                        icon: "exclamationmark.triangle",
                        title: "Chưa nạp được học liệu",
                        detail: msg,
                        ctaTitle: "Thử nạp lại"
                    ) {
                        Task { await study.loadBundledSeed() }
                    }
                default:
                    activeTabContent(isRegular: isRegular)
                }
            }
            .padding(.horizontal, isRegular ? 20 : 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Tiếng Anh")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            studio.warmUpIfNeeded(legacyEssays: study.progress.savedEssays)
        }
        .sheet(isPresented: $studio.showQuickLookupSheet) {
            quickLookupDrawerSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $studio.showAiTutorSheet) {
            privateAiTutorSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $studio.activeQuiz40Deck) { deck in
            IOSQuiz40InteractiveView(deck: deck, studio: studio)
        }
    }

    private func topFiveTabHeader(isRegular: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    fiveTabBar
                    Spacer(minLength: 8)
                    headerUtilityControls
                }
                VStack(alignment: .leading, spacing: 8) {
                    fiveTabBar
                    headerUtilityControls
                }
            }
        }
        .appllamaCard(padding: 12)
    }

    private var fiveTabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(IOSEnglishTabId.orderedTabs, id: \.id) { tab in
                    let active = studio.activeTab == tab.id
                    Button {
                        AppllamaHaptics.selection()
                        if tab.id == IOSEnglishTabId.dictionary && studio.activeTab != IOSEnglishTabId.dictionary {
                            studio.openFullDictionary(query: studio.dictQuery, currentDay: study.progress.currentDay, captureReturn: true)
                        } else {
                            studio.activeTab = tab.id
                        }
                    } label: {
                        VStack(spacing: 5) {
                            Text(tab.label)
                                .font(.subheadline.weight(active ? .bold : .medium))
                                .foregroundStyle(active ? EnglishStudioIosTokens.navyPrimary : .secondary)
                            Capsule()
                                .fill(active ? EnglishStudioIosTokens.goldAccent : Color.clear)
                                .frame(height: 3)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var headerUtilityControls: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
                TextField("Tra nhanh...", text: $quickSearchText)
                    .font(.caption)
                    .frame(minWidth: 115, maxWidth: 165)
                    .submitLabel(.search)
                    .onSubmit {
                        guard !quickSearchText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                        studio.openQuickLookup(quickSearchText)
                    }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(AppllamaTokens.Semantic.surfaceSubtle)
            .clipShape(Capsule())

            Menu("Aa \(Int(studio.lectureFontPx))") {
                ForEach([16.0, 18.0, 20.0, 22.0], id: \.self) { px in
                    Button("Cỡ chữ bài học \(Int(px))px") { studio.lectureFontPx = px }
                }
            }
            .font(.caption.weight(.bold))

            Button {
                studio.showAiTutorSheet = true
            } label: {
                Label("Gia sư AI", systemImage: "sparkles").font(.caption.weight(.semibold))
            }
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private func activeTabContent(isRegular: Bool) -> some View {
        switch studio.activeTab {
        case IOSEnglishTabId.overview, IOSEnglishTabId.lesson:
            IOSEnglishOverviewAndLessonView(studio: studio, study: study, piano: piano, isRegular: isRegular)
        case IOSEnglishTabId.vocab:
            IOSOxfordVocabAndTopicView(studio: studio, study: study, isRegular: isRegular)
        case IOSEnglishTabId.dictionary:
            IOSEnglishDictionaryTabView(studio: studio, study: study, isRegular: isRegular)
        default:
            IOSIeltsWritingWorkspaceView(studio: studio, study: study, ai: ai, isRegular: isRegular)
        }
    }

    private var quickLookupDrawerSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let entry = studio.quickLookupEntry {
                        HStack {
                            Text(entry.term).font(.title2.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                            if !entry.primaryCefr.isEmpty {
                                Text(entry.primaryCefr).font(.caption.weight(.bold))
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(EnglishStudioIosTokens.cefrBadgeBg)
                                    .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk).clipShape(Capsule())
                            }
                        }
                        HStack(spacing: 10) {
                            Text("UK \(entry.ukIpa)").font(.subheadline)
                            Button("🔊 UK") { AppllamaSpeechService.shared.speakUk(entry.term) }.font(.caption).buttonStyle(.bordered)
                            Text("US \(entry.usIpa.isEmpty ? "—" : entry.usIpa)").font(.subheadline)
                            Button("🔊 US") { AppllamaSpeechService.shared.speakUs(entry.term) }.font(.caption).buttonStyle(.bordered)
                        }
                        Divider()
                        ForEach(entry.senses.prefix(3)) { s in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(s.posVi) — \(s.meaningVi)").font(.headline)
                                if !s.exampleEn.isEmpty {
                                    Text(s.exampleEn).font(.subheadline.italic())
                                    Text(s.exampleVi).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .appllamaSubPanel()
                        }
                        Button("Xem đầy đủ tại Từ điển ↗") {
                            studio.openFullDictionary(query: entry.term, posHint: entry.senses.first?.pos ?? "", currentDay: study.progress.currentDay, captureReturn: true)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Text("Không tìm thấy từ \"\(studio.dictQuery)\" trong ngăn Tra nhanh.")
                            .font(.headline)
                        Button("Mở Từ điển để xem gợi ý gần đúng ↗") {
                            studio.openFullDictionary(query: studio.dictQuery, currentDay: study.progress.currentDay, captureReturn: true)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding()
            }
            .navigationTitle("Tra nhanh (Không đổi SRS)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { studio.showQuickLookupSheet = false } } }
        }
    }

    private var privateAiTutorSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hỏi ngữ pháp, cách phân biệt từ vựng Oxford hoặc nhờ gợi ý dàn ý IELTS Ngày \(study.progress.currentDay).")
                    .font(.caption).foregroundStyle(.secondary)
                TextField("Nhập câu hỏi cho Gia sư AI...", text: $aiQuestion)
                    .textFieldStyle(.roundedBorder)
                Button(ai.isRequesting ? "Đang phân tích..." : "Gửi câu hỏi") {
                    let lessonTitle = study.activeEnglishLesson?.title ?? ""
                    ai.evaluateStudyWork(
                        cacheKey: "tutor-\(study.progress.currentDay)-\(aiQuestion.prefix(24))",
                        systemRole: "Bạn là Gia sư IELTS & Cambridge học thuật. Giải thích ngắn gọn, dễ hiểu bằng tiếng Việt kèm ví dụ chuẩn.",
                        userPrompt: "Bài học: \(lessonTitle)\nCâu hỏi: \(aiQuestion)",
                        offlineFallback: study.activeEnglishLesson?.theory ?? "Chế độ ngoại tuyến: Hãy xem thẻ Ngữ pháp và Từ điển Anh–Việt để tra cứu đầy đủ."
                    )
                }
                .buttonStyle(.borderedProminent).disabled(aiQuestion.isEmpty || ai.isRequesting)
                ScrollView {
                    Text(ai.latestFeedback.isEmpty ? ai.statusNote : ai.latestFeedback)
                        .font(.subheadline).textSelection(.enabled)
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Gia sư AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { studio.showAiTutorSheet = false } } }
        }
    }
}
