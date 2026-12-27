import Foundation
import SwiftUI

enum IOSEnglishTabId {
    static let overview = 0
    static let lesson = 1
    static let vocab = 2
    static let ielts = 3      // Stable ID = 3 so IELTS shortcuts never shift!
    static let dictionary = 4 // Displayed between Từ vựng and IELTS.

    static let orderedTabs: [(label: String, icon: String, id: Int)] = [
        ("Tổng quan", "sparkles.rectangle.stack", overview),
        ("Bài học", "book.pages", lesson),
        ("Từ vựng", "rectangle.stack", vocab),
        ("Từ điển", "character.book.closed", dictionary),
        ("IELTS", "graduationcap", ielts)
    ]
}

struct IOSEnglishReturnContext: Equatable {
    let tabId: Int
    let dayNumber: Int
    let lessonSection: Int
    let ieltsMode: Int
    let label: String
}

/// Central @MainActor coordinator for the 5-Tab English Studio, Dictionary state, Quiz40, Reading, and Writing Task 1/2 on iOS.
@MainActor
final class IOSEnglishStudioCoordinator: ObservableObject {
    @Published var activeTab: Int = IOSEnglishTabId.overview
    @Published var lessonSection: Int = 0 // 0=Ngữ pháp, 1=Từ & mẫu câu, 2=Nghe, 3=Nói, 4=Đọc, 5=Viết
    @Published var vocabSubMode: Int = 1  // 0=Hôm nay (SRS), 1=Theo chủ đề (34 chủ đề)
    @Published var ieltsMode: Int = 0     // 0=Writing Task 1 (default first open!), 1=Reading, 2=Writing Task 2
    @Published var lectureFontPx: Double = 18

    @Published var catalogsReady: Bool = false
    @Published var quickLookupEntry: IOSDictionaryEntry? = nil
    @Published var showQuickLookupSheet: Bool = false
    @Published var showAiTutorSheet: Bool = false
    @Published var returnContext: IOSEnglishReturnContext? = nil

    // Dictionary state
    @Published var dictQuery: String = ""
    @Published var dictFilterMode: Int = 0 // 0=Kết quả, 1=Gần đây, 2=Yêu thích, 3=Đã lưu ôn
    @Published var dictResponse: IOSDictionarySearchResponse? = nil
    @Published var dictSelectedEntry: IOSDictionaryEntry? = nil
    @Published var dictHighlightPos: String = ""
    @Published var dictState = IOSDictionaryProfileState()

    // Oxford & Quiz40 & Reading & Writing states
    @Published var oxfordState = IOSOxfordSrsState()
    @Published var selectedTopicPartId: String = "LIF_P01"
    @Published var activeQuiz40Deck: IOSQuiz40Deck? = nil
    @Published var quiz40State = IOSQuiz40ProgressState()
    @Published var activeReadingTest: IOSReadingTestItem? = nil
    @Published var readingState = IOSReadingProgressState()
    @Published var writingState = IOSIeltsWritingProfileState()
    @Published var saveStatusWarning: String = ""

    private let dir = IOSGzipReader.appSupportDir()
    private var warmedUp = false

    init() {
        loadAllStates()
        if let remembered = writingState.rememberedIeltsMode, (0...2).contains(remembered) {
            ieltsMode = remembered
        } else {
            ieltsMode = 0 // First open defaults to Writing Task 1 so chart is immediately visible!
        }
    }

    func warmUpIfNeeded(legacyEssays: [Int: String]) {
        guard !warmedUp else { return }
        warmedUp = true
        Task.detached(priority: .userInitiated) {
            IOSOxfordCatalog.shared.ensureLoaded()
            IOSOfflineDictionaryEngine.shared.ensureLoaded()
            IOSIeltsWritingCatalog.shared.ensureLoaded()
            IOSIeltsReadingCatalog.shared.ensureLoaded()
            await MainActor.run {
                self.migrateLegacyEssaysIfNeeded(legacyEssays)
                if self.dictResponse == nil {
                    self.runDictionarySearch("", recordRecent: false)
                }
                self.catalogsReady = true
            }
        }
    }

    func selectIeltsMode(_ nextMode: Int) {
        ieltsMode = nextMode
        writingState.rememberedIeltsMode = nextMode
        saveWritingState()
    }

    func openQuickLookup(_ term: String) {
        let resp = IOSOfflineDictionaryEngine.shared.search(term, limit: 8)
        quickLookupEntry = resp.primaryHit
        dictQuery = term
        showQuickLookupSheet = true
    }

    func openFullDictionary(query: String, posHint: String = "", currentDay: Int, captureReturn: Bool) {
        if captureReturn && activeTab != IOSEnglishTabId.dictionary {
            let lbl: String
            if activeTab == IOSEnglishTabId.ielts && ieltsMode == 0 {
                lbl = "Quay lại bản nháp Task 1 (Ngày \(currentDay))"
            } else if activeTab == IOSEnglishTabId.ielts && ieltsMode == 2 {
                lbl = "Quay lại bản nháp Task 2 (Ngày \(currentDay))"
            } else if activeTab == IOSEnglishTabId.ielts {
                lbl = "Quay lại bài Đọc IELTS"
            } else if activeTab == IOSEnglishTabId.lesson {
                lbl = "Quay lại Bài học Ngày \(currentDay)"
            } else {
                lbl = "Quay lại vị trí vừa học"
            }
            returnContext = IOSEnglishReturnContext(
                tabId: activeTab, dayNumber: currentDay,
                lessonSection: lessonSection, ieltsMode: ieltsMode, label: lbl
            )
        }
        showQuickLookupSheet = false
        dictHighlightPos = posHint
        dictFilterMode = 0
        activeTab = IOSEnglishTabId.dictionary
        runDictionarySearch(query, recordRecent: !query.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    func restoreReturnContext(selectDay: (Int) -> Void) {
        guard let ctx = returnContext else { return }
        returnContext = nil
        selectDay(ctx.dayNumber)
        lessonSection = ctx.lessonSection
        if ctx.tabId == IOSEnglishTabId.ielts { ieltsMode = ctx.ieltsMode }
        activeTab = ctx.tabId
    }

    func runDictionarySearch(_ query: String, recordRecent: Bool) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        dictQuery = trimmed
        let resp = IOSOfflineDictionaryEngine.shared.search(trimmed)
        dictResponse = resp
        dictSelectedEntry = resp.primaryHit // Nil on miss -> immediately clears stale meaning!
        if recordRecent, let hit = resp.primaryHit, !trimmed.isEmpty {
            dictState.recentQueries.removeAll { $0.caseInsensitiveCompare(hit.term) == .orderedSame }
            dictState.recentQueries.insert(hit.term, at: 0)
            if dictState.recentQueries.count > 35 { dictState.recentQueries = Array(dictState.recentQueries.prefix(35)) }
            saveDictionaryState()
        }
    }

    func toggleDictFavorite(_ term: String) {
        if let idx = dictState.favoriteTerms.firstIndex(where: { $0.caseInsensitiveCompare(term) == .orderedSame }) {
            dictState.favoriteTerms.remove(at: idx)
        } else {
            dictState.favoriteTerms.insert(term, at: 0)
        }
        saveDictionaryState()
    }

    func toggleSavedSense(entry: IOSDictionaryEntry, sense: IOSDictionarySense) {
        let key = "\(entry.term.lowercased())__\(sense.pos.lowercased())__\(sense.senseNumber)"
        if let idx = dictState.savedSenseCards.firstIndex(where: { $0.cardKey == key }) {
            dictState.savedSenseCards.remove(at: idx)
        } else {
            dictState.savedSenseCards.insert(IOSSavedSenseCard(
                cardKey: key, term: entry.term, pos: sense.pos, posVi: sense.posVi,
                cefr: sense.cefr.isEmpty ? entry.primaryCefr : sense.cefr,
                ukIpa: entry.ukIpa, usIpa: entry.usIpa, senseNumber: sense.senseNumber,
                meaningVi: sense.meaningVi, exampleEn: sense.exampleEn, exampleVi: sense.exampleVi
            ), at: 0)
        }
        saveDictionaryState()
    }

    private func migrateLegacyEssaysIfNeeded(_ legacyEssays: [Int: String]) {
        guard !writingState.legacyMigrated else { return }
        writingState.legacyMigrated = true
        for (day, txt) in legacyEssays {
            let clean = txt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let cls = IOSIeltsWritingCatalog.classifyLegacyDraft(clean)
            if cls == 1 || cls == 2, let b = IOSIeltsWritingCatalog.shared.bundle(forDay: day) {
                let pid = cls == 1 ? b.Task1.PromptId : b.Task2.PromptId
                let sk = IOSIeltsWritingCatalog.makeSlotKey(lessonId: b.LessonId, taskNumber: cls, promptId: pid)
                if writingState.slots[sk] == nil {
                    writingState.slots[sk] = IOSIeltsWritingSlotRecord(
                        slotKey: sk, lessonId: b.LessonId, dayNumber: day, taskNumber: cls,
                        promptId: pid, draftText: clean, wordCount: IOSIeltsWritingCatalog.countWords(clean)
                    )
                }
            } else {
                writingState.unclassifiedLegacyDrafts[day] = clean
            }
        }
        saveWritingState()
    }

    private func loadAllStates() {
        dictState = loadJSON("dictionary-state.v1.json") ?? IOSDictionaryProfileState()
        oxfordState = loadJSON("oxford-srs.v1.json") ?? IOSOxfordSrsState()
        quiz40State = loadJSON("quiz40-progress.v1.json") ?? IOSQuiz40ProgressState()
        readingState = loadJSON("ielts-reading-progress.v1.json") ?? IOSReadingProgressState()
        writingState = loadJSON("ielts-writing-progress.v1.json") ?? IOSIeltsWritingProfileState()
    }

    func saveDictionaryState() { _ = saveJSON(dictState, "dictionary-state.v1.json") }
    func saveOxfordState() { _ = saveJSON(oxfordState, "oxford-srs.v1.json") }
    func saveQuiz40State() { _ = saveJSON(quiz40State, "quiz40-progress.v1.json") }
    func saveReadingState() { _ = saveJSON(readingState, "ielts-reading-progress.v1.json") }
    func saveWritingState() {
        if saveJSON(writingState, "ielts-writing-progress.v1.json") {
            saveStatusWarning = ""
        } else {
            saveStatusWarning = "Không lưu được xuống bộ nhớ máy — nội dung nháp vẫn được giữ trên màn hình."
        }
    }

    private func loadJSON<T: Decodable>(_ file: String) -> T? {
        guard let d = try? Data(contentsOf: dir.appendingPathComponent(file)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    private func saveJSON<T: Encodable>(_ val: T, _ file: String) -> Bool {
        guard let d = try? JSONEncoder().encode(val) else { return false }
        do {
            try d.write(to: dir.appendingPathComponent(file), options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
