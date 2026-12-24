import Foundation

/// Asynchronous offline loader for standalone_seed.json (360 English days, 3000+ Oxford words, 39 papers, 60 Piano lessons).
@MainActor
final class StandaloneSeedStore: ObservableObject {
    @Published private(set) var screenState: AppllamaScreenState = .skeleton
    @Published private(set) var englishLessons: [SeedEnglishLesson] = []
    @Published private(set) var vocabDays: [SeedVocabDay] = []
    @Published private(set) var pianoLessons: [SeedPianoLesson] = []
    @Published private(set) var papers: [SeedScientificPaper] = []
    @Published private(set) var allDictionaryWords: [SeedVocabWord] = []
    @Published private(set) var contentRevision: Int = 0
    @Published var progress = PersistedStudyProgress()

    private var bundledEnglish: [SeedEnglishLesson] = []
    private var bundledPiano: [SeedPianoLesson] = []
    private var exactLexicon: [String: SeedVocabWord] = [:]
    private let progressURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("VietDung2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.progressURL = dir.appendingPathComponent("study-progress.json")
        loadProgress()
        Task { await loadBundledSeed() }
    }

    func loadBundledSeed() async {
        screenState = .skeleton
        let loaded = await Task.detached(priority: .userInitiated) { () throws -> (StandaloneSeedRoot, [SeedVocabWord], [String: SeedVocabWord]) in
            guard let url = Bundle.main.url(forResource: "standalone_seed", withExtension: "json") else {
                throw NSError(domain: "VietDung2", code: 404, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy gói học liệu offline standalone_seed.json."])
            }
            let data = try Data(contentsOf: url, options: [.mappedIfSafe])
            let root = try JSONDecoder().decode(StandaloneSeedRoot.self, from: data)
            var dictMap: [String: SeedVocabWord] = [:]
            var ordered: [SeedVocabWord] = []
            for vDay in root.vocabDays {
                for w in vDay.words {
                    let key = w.term.lowercased()
                    if dictMap[key] == nil {
                        dictMap[key] = w
                        ordered.append(w)
                    }
                }
            }
            ordered.sort { $0.term.localizedCaseInsensitiveCompare($1.term) == .orderedAscending }
            return (root, ordered, dictMap)
        }.result

        switch loaded {
        case let .success((root, orderedWords, dictMap)):
            self.bundledEnglish = root.englishLessons.sorted { $0.day < $1.day }
            self.bundledPiano = root.pianoLessons.sorted { $0.day < $1.day }
            self.vocabDays = root.vocabDays.sorted { $0.day < $1.day }
            self.papers = root.papers
            self.allDictionaryWords = orderedWords
            self.exactLexicon = dictMap
            self.mergeCustomLessons()
            self.screenState = .populated
        case let .failure(err):
            self.screenState = .error(message: err.localizedDescription)
        }
    }

    var activeEnglishLesson: SeedEnglishLesson? {
        englishLessons.first(where: { $0.day == progress.currentDay }) ?? englishLessons.first
    }

    var activeDayWords: [SeedVocabWord] {
        vocabDays.first(where: { $0.day == progress.currentDay })?.words ?? []
    }

    var maxEnglishDay: Int { max(360, englishLessons.map(\.day).max() ?? 360) }
    var maxPianoDay: Int { max(60, pianoLessons.map(\.day).max() ?? 60) }

    func reloadCustomContent() {
        mergeCustomLessons()
        contentRevision += 1
    }

    private func mergeCustomLessons() {
        var eng = bundledEnglish
        for c in IOSUserContentStore.loadCustomEnglishLessons() {
            if let i = eng.firstIndex(where: { $0.id == c.id }) { eng[i] = c } else { eng.append(c) }
        }
        englishLessons = eng.sorted { $0.day < $1.day }
        var pi = bundledPiano
        for c in IOSUserContentStore.loadCustomPianoLessons() {
            if let i = pi.firstIndex(where: { $0.id == c.id }) { pi[i] = c } else { pi.append(c) }
        }
        pianoLessons = pi.sorted { $0.day < $1.day }
    }

    func selectDay(_ day: Int) {
        progress.currentDay = min(maxEnglishDay, max(1, day))
        AppllamaHaptics.selection()
        saveProgress()
    }

    func toggleMasteredWord(_ term: String) {
        let key = term.lowercased()
        let today = MobileLedgerStore.currentVietnamBookDay()
        if progress.masteredTerms.contains(key) {
            progress.masteredTerms.remove(key)
            progress.dailyActivity[today]?.masteredWords.remove(key)
        } else {
            progress.masteredTerms.insert(key)
            var rec = progress.dailyActivity[today] ?? StudyDayActivityRecord()
            rec.masteredWords.insert(key)
            progress.dailyActivity[today] = rec
        }
        AppllamaHaptics.selection()
        saveProgress()
    }

    func markEnglishDayComplete(_ day: Int) {
        progress.completedEnglishDays.insert(day)
        let today = MobileLedgerStore.currentVietnamBookDay()
        var rec = progress.dailyActivity[today] ?? StudyDayActivityRecord()
        rec.englishDays.insert(day)
        progress.dailyActivity[today] = rec
        AppllamaHaptics.success()
        saveProgress()
    }

    func togglePianoLessonComplete(_ day: Int) {
        let today = MobileLedgerStore.currentVietnamBookDay()
        if progress.completedPianoDays.contains(day) {
            progress.completedPianoDays.remove(day)
            progress.dailyActivity[today]?.pianoLessons.remove(day)
        } else {
            progress.completedPianoDays.insert(day)
            var rec = progress.dailyActivity[today] ?? StudyDayActivityRecord()
            rec.pianoLessons.insert(day)
            progress.dailyActivity[today] = rec
        }
        AppllamaHaptics.success()
        saveProgress()
    }

    func saveEssayDraft(day: Int, text: String) {
        progress.savedEssays[day] = text
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let today = MobileLedgerStore.currentVietnamBookDay()
            var rec = progress.dailyActivity[today] ?? StudyDayActivityRecord()
            rec.essayDays.insert(day)
            progress.dailyActivity[today] = rec
        }
        saveProgress()
    }

    func updateDailyGoalTarget(_ target: Int?) {
        progress.dailyGoalTarget = (target ?? 0) > 0 ? target : nil
        AppllamaHaptics.selection()
        saveProgress()
    }

    func suggestWords(query: String, limit: Int = 40) -> [SeedVocabWord] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(allDictionaryWords.prefix(limit)) }
        var prefixes: [SeedVocabWord] = []
        var contains: [SeedVocabWord] = []
        for w in allDictionaryWords {
            let lower = w.term.lowercased()
            if lower.hasPrefix(q) {
                prefixes.append(w)
                if prefixes.count >= limit { break }
            } else if contains.count < limit && (lower.contains(q) || w.meaningVi.lowercased().contains(q)) {
                contains.append(w)
            }
        }
        return Array((prefixes + contains).prefix(limit))
    }

    func lookupTappedToken(_ rawToken: String) -> SeedVocabWord? {
        let cleaned = rawToken.lowercased().trimmingCharacters(in: CharacterSet.letters.inverted)
        guard !cleaned.isEmpty else { return nil }
        if let hit = exactLexicon[cleaned] { return hit }
        for suffix in ["s", "es", "ed", "d", "ing", "ly"] where cleaned.count > suffix.count + 2 && cleaned.hasSuffix(suffix) {
            let stem = String(cleaned.dropLast(suffix.count))
            if let hit = exactLexicon[stem] { return hit }
            if let hit = exactLexicon[stem + "e"] { return hit }
        }
        return suggestWords(query: cleaned, limit: 1).first
    }

    func applyImportedProgress(_ incoming: PersistedStudyProgress) {
        progress.completedEnglishDays.formUnion(incoming.completedEnglishDays)
        progress.completedPianoDays.formUnion(incoming.completedPianoDays)
        progress.masteredTerms.formUnion(incoming.masteredTerms)
        for (k, v) in incoming.savedEssays where (progress.savedEssays[k] ?? "").count < v.count {
            progress.savedEssays[k] = v
        }
        for (dayKey, incomingRec) in incoming.dailyActivity {
            var cur = progress.dailyActivity[dayKey] ?? StudyDayActivityRecord()
            cur.formUnion(incomingRec)
            progress.dailyActivity[dayKey] = cur
        }
        if progress.dailyGoalTarget == nil, let t = incoming.dailyGoalTarget, t > 0 {
            progress.dailyGoalTarget = t
        }
        progress.currentDay = max(progress.currentDay, incoming.currentDay)
        saveProgress()
    }

    private func loadProgress() {
        guard let data = try? Data(contentsOf: progressURL),
              let p = try? JSONDecoder().decode(PersistedStudyProgress.self, from: data) else { return }
        progress = p
    }

    private func saveProgress() {
        if let data = try? JSONEncoder().encode(progress) {
            try? data.write(to: progressURL, options: .atomic)
        }
    }
}
