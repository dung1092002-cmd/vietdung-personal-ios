import SwiftUI

/// Dedicated Oxford Vocabulary Studio: Today's SRS Plan (A/B/C) & 34 Semantic Topics / 329 Situational Parts + 40-Question Quiz.
struct IOSOxfordVocabAndTopicView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    let isRegular: Bool

    @State private var topicQuery: String = ""
    @State private var cefrFilter: String = "ALL"
    @State private var flashIdx: Int = 0
    @State private var flashFlipped: Bool = false

    var body: some View {
        let ox = IOSOxfordCatalog.shared
        ox.ensureLoaded()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Chế độ Từ vựng Oxford", selection: $studio.vocabSubMode) {
                    Text("Theo 34 Chủ đề Oxford").tag(1)
                    Text("Ôn thẻ SRS hôm nay").tag(0)
                }
                .pickerStyle(.segmented)
            }
            .appllamaCard(padding: 12)

            if studio.vocabSubMode == 0 {
                todaySrsPlanSection(ox: ox)
            } else {
                semanticTopicBrowserSection(ox: ox)
            }
        }
    }

    private func todaySrsPlanSection(ox: IOSOxfordCatalog) -> some View {
        let todayWords = ox.wordsForDay(study.progress.currentDay, planCode: studio.oxfordState.planCode, halfLoad: studio.oxfordState.halfLoadMode)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Lộ trình Oxford 3000 · Ngày \(study.progress.currentDay)").font(.headline)
                    Spacer()
                    Menu("Phương án \(studio.oxfordState.planCode) ▾") {
                        Button("Phương án A · 30 từ/ngày + ngày ôn") { studio.oxfordState.planCode = "A"; studio.saveOxfordState() }
                        Button("Phương án B · 90 ngày (40 từ/ngày)") { studio.oxfordState.planCode = "B"; studio.saveOxfordState() }
                        Button("Phương án C · Mốc 90 ngày 2.340 từ") { studio.oxfordState.planCode = "C"; studio.saveOxfordState() }
                    }
                    .font(.caption.weight(.bold))
                }
                Toggle("Học nửa số từ mới hôm nay (\(todayWords.count) từ)", isOn: Binding(
                    get: { studio.oxfordState.halfLoadMode },
                    set: { studio.oxfordState.halfLoadMode = $0; studio.saveOxfordState() }
                ))
                .font(.caption)
            }
            .appllamaCard()

            if let current = todayWords.isEmpty ? nil : todayWords[min(max(0, flashIdx), todayWords.count - 1)] {
                VStack(spacing: 12) {
                    Text("Thẻ \(min(flashIdx + 1, todayWords.count))/\(todayWords.count) · \(current.cefr) · \(current.topicTitleVi)")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(current.term).font(.system(size: 30, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                    HStack(spacing: 12) {
                        Button("🇬🇧 \(current.ukIpa)") { AppllamaSpeechService.shared.speakUk(current.term) }.font(.caption).buttonStyle(.bordered)
                        if !current.usIpa.isEmpty {
                            Button("🇺🇸 \(current.usIpa)") { AppllamaSpeechService.shared.speakUs(current.term) }.font(.caption).buttonStyle(.bordered)
                        }
                    }
                    if flashFlipped {
                        Divider()
                        Text("\(EnglishStudioIosTokens.shortPosVi(current.pos)) — \(current.meaningVi)").font(.headline)
                        Text(current.exampleEn).font(.subheadline.italic()).multilineTextAlignment(.center)
                        Text(current.exampleVi).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    } else {
                        Button("Chạm để lật xem nghĩa & câu ví dụ") { flashFlipped = true }
                            .font(.subheadline).buttonStyle(.bordered)
                    }
                    HStack {
                        Button("← Trước") { flashIdx = max(0, flashIdx - 1); flashFlipped = false }.buttonStyle(.bordered)
                        Button("Xem ở Từ điển ↗") {
                            studio.openFullDictionary(query: current.term, posHint: current.pos, currentDay: study.progress.currentDay, captureReturn: true)
                        }.font(.caption).buttonStyle(.bordered)
                        Spacer()
                        Button("Đã nhớ (+SRS)") {
                            recordSrsReview(wordId: current.id, remembered: true)
                            study.toggleMasteredWord(current.term)
                            flashIdx = (flashIdx + 1) % max(1, todayWords.count)
                            flashFlipped = false
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .appllamaCard()
            }
        }
    }

    private func semanticTopicBrowserSection(ox: IOSOxfordCatalog) -> some View {
        let matchedParts = ox.searchParts(topicQuery, cefr: cefrFilter)
        let activePart = ox.partById[studio.selectedTopicPartId] ?? matchedParts.first ?? ox.parts.first

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                TextField("Tìm chủ đề, tình huống hoặc từ tiếng Việt/Anh...", text: $topicQuery)
                    .textFieldStyle(.roundedBorder)
                Menu("CEFR: \(cefrFilter)") {
                    ForEach(["ALL", "A1", "A2", "B1", "B2"], id: \.self) { lv in
                        Button(lv == "ALL" ? "Tất cả A1–B2" : lv) { cefrFilter = lv }
                    }
                }
                .font(.caption.weight(.semibold))
            }
            .appllamaCard(padding: 12)

            if isRegular {
                HStack(alignment: .top, spacing: 16) {
                    topicPartListColumn(parts: matchedParts).frame(width: 295)
                    if let activePart { activePartDetailColumn(ox: ox, part: activePart).frame(maxWidth: .infinity) }
                }
            } else {
                topicPartListColumn(parts: matchedParts)
                if let activePart { activePartDetailColumn(ox: ox, part: activePart) }
            }
        }
    }

    private func topicPartListColumn(parts: [IOSOxfordTopicPart]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                Text("34 Chủ đề · \(parts.count) phần khớp").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                ForEach(parts) { part in
                    let sel = part.partId == studio.selectedTopicPartId
                    Button {
                        studio.selectedTopicPartId = part.partId
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(part.displayTitle).font(.subheadline.weight(sel ? .bold : .semibold))
                                Spacer()
                                Text("\(part.wordIds.count) từ").font(.caption2).foregroundStyle(.secondary)
                            }
                            Text(part.situationVi).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .padding(8)
                        .background(sel ? EnglishStudioIosTokens.softSelectionBg : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: isRegular ? 540 : 210)
        .appllamaCard()
    }

    private func activePartDetailColumn(ox: IOSOxfordCatalog, part: IOSOxfordTopicPart) -> some View {
        let words = part.wordIds.compactMap { ox.byId[$0] }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(part.displayTitle).font(.title3.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                Text("\(part.situationVi)  ·  \(words.count) từ cốt lõi (tách biệt hoàn toàn khỏi mẫu câu ngữ pháp)")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button("🎯 Kiểm tra 40 câu Từ vựng") {
                        if let deck = IOSQuiz40Catalog.shared.getOxfordDeck(forPartId: part.partId) {
                            studio.activeQuiz40Deck = deck
                        }
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.borderedProminent)

                    Button("📖 Đọc bài IELTS phủ 100% từ phần này") {
                        if let test = IOSIeltsReadingCatalog.shared.makeTopicTest(partId: part.partId) {
                            studio.activeReadingTest = test
                            studio.selectIeltsMode(1)
                            studio.activeTab = IOSEnglishTabId.ielts
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                }
            }
            .appllamaCard()

            ForEach(Array(words.enumerated()), id: \.element.id) { idx, w in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("\(idx + 1). \(w.term)").font(.headline.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                        Text(w.cefr).font(.caption2.weight(.bold)).padding(.horizontal, 7).padding(.vertical, 2)
                            .background(EnglishStudioIosTokens.cefrBadgeBg).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk).clipShape(Capsule())
                        Text(EnglishStudioIosTokens.shortPosVi(w.pos)).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("🇬🇧 UK") { AppllamaSpeechService.shared.speakUk(w.term) }.font(.caption2).buttonStyle(.bordered)
                        Button("🇺🇸 US") { AppllamaSpeechService.shared.speakUs(w.term) }.font(.caption2).buttonStyle(.bordered)
                    }
                    Text("UK \(w.ukIpa)   ·   US \(w.usIpa.isEmpty ? "—" : w.usIpa)").font(.caption).foregroundStyle(.secondary)
                    Text(w.meaningVi).font(.subheadline.weight(.semibold))
                    if !w.exampleEn.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.exampleEn).font(.caption.italic()).textSelection(.enabled)
                            Text(w.exampleVi).font(.caption).foregroundStyle(.secondary)
                        }
                        .appllamaSubPanel()
                    }
                }
                .appllamaCard(padding: 12)
            }
        }
    }

    private func recordSrsReview(wordId: String, remembered: Bool) {
        let intervals = [1, 3, 7, 14, 30, 60]
        var card = studio.oxfordState.cards[wordId] ?? IOSOxfordSrsCard(wordId: wordId, stage: 0, dueDayOffset: 1, correctStreak: 0, lapses: 0)
        if remembered {
            card.stage = min(intervals.count - 1, card.stage + 1)
            card.correctStreak += 1
        } else {
            card.stage = max(0, card.stage - 1)
            card.lapses += 1
        }
        card.dueDayOffset = study.progress.currentDay + intervals[card.stage]
        studio.oxfordState.cards[wordId] = card
        studio.saveOxfordState()
    }
}
