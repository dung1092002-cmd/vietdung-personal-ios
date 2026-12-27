import SwiftUI

/// Full-bleed Quiet Luxury 5-Tab English Hub on iPadOS & iOS: Tổng quan | Bài học | Từ vựng | Từ điển | IELTS.
struct EnglishHubView: View {
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var ai: IndependentAiClient
    let openDictionary: () -> Void

    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @Environment(\.horizontalSizeClass) private var sizeClass
    @StateObject private var studio = IOSEnglishStudioCoordinator()
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    @State private var quickSearchText: String = ""
    @State private var aiQuestion: String = ""

    private var preferredScheme: ColorScheme? {
        themeMode == "light" ? .light : (themeMode == "dark" ? .dark : nil)
    }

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
                        icon: "exclamationmark.triangle", title: "Chưa nạp được học liệu",
                        detail: msg, ctaTitle: "Thử nạp lại"
                    ) { Task { await study.loadBundledSeed() } }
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
            studio.warmUpIfNeeded(currentLessonDay: study.progress.currentDay, legacyEssays: study.progress.savedEssays)
        }
        .sheet(isPresented: $studio.showQuickLookupSheet) {
            quickLookupDrawerSheet
                .preferredColorScheme(preferredScheme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $studio.showAiTutorSheet) {
            privateAiTutorSheet
                .preferredColorScheme(preferredScheme)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $studio.activeQuiz40Deck) { deck in
            IOSQuiz40InteractiveView(deck: deck, studio: studio)
                .preferredColorScheme(preferredScheme)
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
                                .font(fontScale.font(.subbody, weight: active ? .bold : .medium))
                                .foregroundStyle(active ? EnglishStudioIosTokens.activeTabInk : EnglishStudioIosTokens.mutedInk)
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
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                TextField(
                    "",
                    text: $quickSearchText,
                    prompt: Text("Tra nhanh...").foregroundColor(EnglishStudioIosTokens.mutedInk)
                )
                .font(fontScale.font(.meta))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
                .frame(minWidth: 118, maxWidth: 170)
                .submitLabel(.search)
                .onSubmit {
                    guard !quickSearchText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    studio.openQuickLookup(quickSearchText)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(EnglishStudioIosTokens.inputFieldBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(EnglishStudioIosTokens.inputFieldBorder, lineWidth: 1))

            IOSEnglishAaControlView()

            Button { studio.showAiTutorSheet = true } label: {
                Label("Gia sư AI", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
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
                            Text(entry.term)
                                .font(fontScale.font(.heroWord, weight: .bold))
                                .foregroundStyle(EnglishStudioIosTokens.titleInk)
                            if !entry.primaryCefr.isEmpty {
                                Text(entry.primaryCefr).font(fontScale.font(.meta, weight: .bold))
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(EnglishStudioIosTokens.cefrBadgeBg)
                                    .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk).clipShape(Capsule())
                            }
                        }
                        HStack(spacing: 10) {
                            Text("UK \(entry.ukIpa)").font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                            Button("🔊 UK") { AppllamaSpeechService.shared.speakUk(entry.term) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                            Text("US \(entry.usIpa.isEmpty ? "—" : entry.usIpa)").font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                            Button("🔊 US") { AppllamaSpeechService.shared.speakUs(entry.term) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                        }
                        Divider()
                        ForEach(entry.senses.prefix(3)) { s in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(s.posVi) — \(s.meaningVi)").font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                                if !s.exampleEn.isEmpty {
                                    Text(s.exampleEn).font(fontScale.font(.body, italic: true)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                                    Text(s.exampleVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                                }
                            }.appllamaSubPanel()
                        }
                        Button("Xem đầy đủ tại Từ điển ↗") {
                            studio.openFullDictionary(query: entry.term, posHint: entry.senses.first?.pos ?? "", currentDay: study.progress.currentDay, captureReturn: true)
                        }
                        .font(fontScale.font(.subbody, weight: .bold)).buttonStyle(.borderedProminent)
                    } else {
                        Text("Không tìm thấy từ \"\(studio.dictQuery)\" trong ngăn Tra nhanh.")
                            .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        Button("Mở Từ điển để xem gợi ý gần đúng ↗") {
                            studio.openFullDictionary(query: studio.dictQuery, currentDay: study.progress.currentDay, captureReturn: true)
                        }
                        .font(fontScale.font(.subbody, weight: .bold)).buttonStyle(.borderedProminent)
                    }
                }
                .padding()
            }
            .background(AppllamaTokens.Semantic.canvas)
            .navigationTitle("Tra nhanh (Không đổi SRS)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { studio.showQuickLookupSheet = false } } }
        }
    }

    private var privateAiTutorSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hỏi ngữ pháp, cách phân biệt từ vựng Oxford hoặc nhờ gợi ý dàn ý IELTS Ngày \(study.progress.currentDay).")
                    .font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                TextField("Nhập câu hỏi cho Gia sư AI...", text: $aiQuestion).textFieldStyle(.roundedBorder)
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
                        .font(fontScale.font(.body)).foregroundStyle(EnglishStudioIosTokens.bodyInk).textSelection(.enabled)
                }
                Spacer()
            }
            .padding()
            .background(AppllamaTokens.Semantic.canvas)
            .navigationTitle("Gia sư AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Đóng") { studio.showAiTutorSheet = false } } }
        }
    }
}
