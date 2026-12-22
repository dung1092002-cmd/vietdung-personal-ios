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

struct PersistedStudyProgress: Codable {
    var currentDay: Int = 1
    var completedEnglishDays: Set<Int> = []
    var completedPianoDays: Set<Int> = []
    var masteredTerms: Set<String> = []
    var savedEssays: [Int: String] = [:]
}
