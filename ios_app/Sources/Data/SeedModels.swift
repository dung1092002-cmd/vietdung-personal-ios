import Foundation

struct SeedQuizItem: Codable, Hashable {
    let q: String
    let opts: [String]
    let ans: String
    let exp: String
}

struct SeedVocabWord: Codable, Identifiable, Hashable {
    var id: String { "\(term.lowercased())|\(pos)" }
    let term: String
    let ipa: String
    let pos: String
    let cefr: String
    let meaningVi: String
    let detailedExplanation: String
    let exampleEn: String
    let exampleVi: String
}

struct SeedVocabDay: Codable, Hashable {
    let day: Int
    let words: [SeedVocabWord]
}

struct SeedEnglishLesson: Codable, Identifiable, Hashable {
    let id: String
    let day: Int
    let phaseIndex: Int
    let phaseTitle: String
    let title: String
    let goal: String
    let standardTag: String
    let theory: String
    let readingTitle: String
    let readingBody: String
    let listeningTitle: String
    let listeningTranscript: String
    let practicePrompt: String
    let modelAnswer: String
    let quizzes: [SeedQuizItem]
}

struct SeedPianoLesson: Codable, Identifiable, Hashable {
    let id: String
    let day: Int
    let phaseIndex: Int
    let phaseTitle: String
    let title: String
    let goal: String
    let source: String
    let standardTag: String
    let formulaSheet: String
    let theory: String
    let practicePrompt: String
    let modelAnswer: String
    let rubric: String
    let vocabs: [SeedVocabWord]?
    let quizzes: [SeedQuizItem]
}

struct SeedPaperGlossary: Codable, Hashable {
    let term: String
    let meaningVi: String
}

struct SeedScientificPaper: Codable, Identifiable, Hashable {
    let id: String
    let category: String
    let titleEn: String
    let titleVi: String
    let journal: String
    let paragraphsEn: [String]
    let paragraphsVi: [String]
    let glossary: [SeedPaperGlossary]
}

struct StandaloneSeedRoot: Decodable {
    let version: String?
    let vocabDays: [SeedVocabDay]
    let papers: [SeedScientificPaper]
    let pianoLessons: [SeedPianoLesson]
    let englishLessons: [SeedEnglishLesson]
}

struct StudyDayActivityRecord: Codable, Equatable {
    var englishDays: Set<Int> = []
    var pianoLessons: Set<Int> = []
    var masteredWords: Set<String> = []
    var essayDays: Set<Int> = []

    mutating func formUnion(_ other: StudyDayActivityRecord) {
        englishDays.formUnion(other.englishDays)
        pianoLessons.formUnion(other.pianoLessons)
        masteredWords.formUnion(other.masteredWords)
        essayDays.formUnion(other.essayDays)
    }
}

struct PersistedStudyProgress: Codable {
    var currentDay: Int = 1
    var completedEnglishDays: Set<Int> = []
    var completedPianoDays: Set<Int> = []
    var masteredTerms: Set<String> = []
    var savedEssays: [Int: String] = [:]
    var dailyActivity: [String: StudyDayActivityRecord] = [:]
    var dailyGoalTarget: Int? = nil

    init() {}

    enum CodingKeys: String, CodingKey {
        case currentDay, completedEnglishDays, completedPianoDays, masteredTerms, savedEssays, dailyActivity, dailyGoalTarget
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        currentDay = try c.decodeIfPresent(Int.self, forKey: .currentDay) ?? 1
        completedEnglishDays = try c.decodeIfPresent(Set<Int>.self, forKey: .completedEnglishDays) ?? []
        completedPianoDays = try c.decodeIfPresent(Set<Int>.self, forKey: .completedPianoDays) ?? []
        masteredTerms = try c.decodeIfPresent(Set<String>.self, forKey: .masteredTerms) ?? []
        savedEssays = try c.decodeIfPresent([Int: String].self, forKey: .savedEssays) ?? [:]
        dailyActivity = try c.decodeIfPresent([String: StudyDayActivityRecord].self, forKey: .dailyActivity) ?? [:]
        dailyGoalTarget = try c.decodeIfPresent(Int.self, forKey: .dailyGoalTarget)
    }
}
