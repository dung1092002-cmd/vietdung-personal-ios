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

/// Central @MainActor coordinator for the 5-Tab English Studio, Daily Oxford Schedule, Dictionary, Quiz40, Reading & Writing.
@MainActor
final class IOSEnglishStudioCoordinator: ObservableObject {
    @Published var activeTab: Int = IOSEnglishTabId.overview
    @Published var lessonSection: Int = 0 // 0=Ngữ pháp, 1=Từ & mẫu câu, 2=Nghe, 3=Nói, 4=Đọc, 5=Viết
    @Published var vocabSubMode: Int = 0  // 0=Từ mới theo ngày (DEFAULT!), 1=Theo chủ đề, 2=Ôn đến hạn
    @Published var ieltsMode: Int = 0     // 0=Writing Task 1 (default first open!), 1=Reading, 2=Writing Task 2

    @Published var catalogsReady: Bool = false
    @Published var quickLookupEntry: IOSDictionaryEntry? = nil
    @Published var showQuickLookupSheet: Bool = false
    @Published var showAiTutorSheet: Bool = false
    @Published var returnContext: IOSEnglishReturnContext? = nil

    // Dictionary state
    @Published var dictQuery: String = ""
    @Published var dictFilterMode: Int = 0
    @Published var dictResponse: IOSDictionarySearchResponse? = nil
    @Published var dictSelectedEntry: IOSDictionaryEntry? = nil
    @Published var dictHighlightPos: String = ""
    @Published var dictState = IOSDictionaryProfileState()

    // Oxford Course V2 Schedule & SRS state
    @Published var oxfordCourse = IOSOxfordCourseState()
    @Published var oxfordSchedule: [IOSOxfordSessionSlot] = []
    @Published var viewingSessionNumber: Int = 1
    @Published var selectedTodaySliceIdx: Int = 0
    @Published var selectedTopicPartId: String = "LIF_P01"

    // Quiz40, Reading & Writing states
    @Published var activeQuiz40Deck: IOSQuiz40Deck? = nil
    @Published var quiz40State = IOSQuiz40ProgressState()
    @Published var activeReadingTest: IOSReadingTestItem? = nil
    @Published var readingState = IOSReadingProgressState()
    @Published var writingState = IOSIeltsWritingProfileState()
    @Published var saveStatusWarning: String = ""

    let dir = IOSGzipReader.appSupportDir()
    private var warmedUp = false

    init() {
        loadAllStates()
        if let remembered = writingState.rememberedIeltsMode, (0...2).contains(remembered) {
            ieltsMode = remembered
        } else {
            ieltsMode = 0
        }
    }

    func warmUpIfNeeded(currentLessonDay: Int, legacyEssays: [Int: String]) {
        guard !warmedUp else { return }
        warmedUp = true
        Task.detached(priority: .userInitiated) {
            IOSOxfordCatalog.shared.ensureLoaded()
            IOSOfflineDictionaryEngine.shared.ensureLoaded()
            IOSIeltsWritingCatalog.shared.ensureLoaded()
            IOSIeltsReadingCatalog.shared.ensureLoaded()
            await MainActor.run {
                self.migrateLegacyStatesIfNeeded(currentLessonDay: currentLessonDay, legacyEssays: legacyEssays)
                if self.oxfordCourse.isActivated {
                    self.rebuildOxfordSchedule()
                }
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
            let lbl = activeTab == IOSEnglishTabId.ielts
                ? (ieltsMode == 0 ? "Quay lại bản nháp Task 1 (Ngày \(currentDay))" : (ieltsMode == 2 ? "Quay lại bản nháp Task 2 (Ngày \(currentDay))" : "Quay lại bài Đọc IELTS"))
                : (activeTab == IOSEnglishTabId.lesson ? "Quay lại Bài học Ngày \(currentDay)" : "Quay lại vị trí vừa học")
            returnContext = IOSEnglishReturnContext(tabId: activeTab, dayNumber: currentDay, lessonSection: lessonSection, ieltsMode: ieltsMode, label: lbl)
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
        dictSelectedEntry = resp.primaryHit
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
        } else { dictState.favoriteTerms.insert(term, at: 0) }
        saveDictionaryState()
    }

    func toggleSavedSense(entry: IOSDictionaryEntry, sense: IOSDictionarySense) {
        let key = "\(entry.term.lowercased())__\(sense.pos.lowercased())__\(sense.senseNumber)"
        if let idx = dictState.savedSenseCards.firstIndex(where: { $0.cardKey == key }) {
            dictState.savedSenseCards.remove(at: idx)
        } else {
            dictState.savedSenseCards.insert(IOSSavedSenseCard(cardKey: key, term: entry.term, pos: sense.pos, posVi: sense.posVi, cefr: sense.cefr.isEmpty ? entry.primaryCefr : sense.cefr, ukIpa: entry.ukIpa, usIpa: entry.usIpa, senseNumber: sense.senseNumber, meaningVi: sense.meaningVi, exampleEn: sense.exampleEn, exampleVi: sense.exampleVi), at: 0)
        }
        saveDictionaryState()
    }

    private func loadAllStates() {
        dictState = loadJSON("dictionary-state.v1.json") ?? IOSDictionaryProfileState()
        if let v2: IOSOxfordCourseState = loadJSON("oxford-course.v2.json") {
            oxfordCourse = v2
            viewingSessionNumber = max(1, v2.activeSessionNumber)
        }
        quiz40State = loadJSON("quiz40-progress.v1.json") ?? IOSQuiz40ProgressState()
        readingState = loadJSON("ielts-reading-progress.v1.json") ?? IOSReadingProgressState()
        writingState = loadJSON("ielts-writing-progress.v1.json") ?? IOSIeltsWritingProfileState()
    }

    func saveDictionaryState() { _ = saveJSON(dictState, "dictionary-state.v1.json") }
    func saveOxfordCourse() { _ = saveJSON(oxfordCourse, "oxford-course.v2.json") }
    func saveQuiz40State() { _ = saveJSON(quiz40State, "quiz40-progress.v1.json") }
    func saveReadingState() { _ = saveJSON(readingState, "ielts-reading-progress.v1.json") }
    func saveWritingState() {
        saveStatusWarning = saveJSON(writingState, "ielts-writing-progress.v1.json") ? "" : "Không lưu được xuống bộ nhớ máy — nội dung nháp vẫn được giữ trên màn hình."
    }

    func loadJSON<T: Decodable>(_ file: String) -> T? {
        guard let d = try? Data(contentsOf: dir.appendingPathComponent(file)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    func saveJSON<T: Encodable>(_ val: T, _ file: String) -> Bool {
        guard let d = try? JSONEncoder().encode(val) else { return false }
        do { try d.write(to: dir.appendingPathComponent(file), options: .atomic); return true }
        catch { return false }
    }
}
