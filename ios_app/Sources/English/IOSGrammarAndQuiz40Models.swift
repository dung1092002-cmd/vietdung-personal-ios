import Foundation

struct IOSGrammarRoleSpan: Codable, Hashable {
    let RoleTag: String
    let Text: String
}

struct IOSGrammarSwapChallenge: Codable, Hashable {
    let PromptVi: String
    let StemEn: String
    let Choices: [String]
    let CorrectIndex: Int
    let ChoiceFeedbacksVi: [String]
}

struct IOSGrammarPatternCard: Codable, Identifiable, Hashable {
    var id: String { CardId }
    let CardId: String
    let PatternFormula: String
    let Replacers: [String]
    let SentenceEn: String
    let RoleSpans: [IOSGrammarRoleSpan]
    let TranslationVi: String
    let GrammarPointVi: String
    let PhoneticAndDetailNoteVi: String
    let SwapDrill: IOSGrammarSwapChallenge
}

struct IOSGrammarPatternGroup: Codable, Identifiable, Hashable {
    var id: String { GroupId }
    let GroupId: String
    let GroupTitleVi: String
    let GroupRuleNoteVi: String
    let Cards: [IOSGrammarPatternCard]
}

struct IOSLessonGrammarBundle: Codable, Identifiable, Hashable {
    var id: String { LessonId }
    let LessonId: String
    let DayNumber: Int
    let StructureTitleVi: String
    let AllowedRoleTags: [String]
    let Groups: [IOSGrammarPatternGroup]
}

struct IOSGrammarPatternsPayload: Decodable {
    let Lessons: [IOSLessonGrammarBundle]
}

struct IOSQuiz40ChoiceQuestion: Codable, Identifiable, Hashable {
    var id: Int { Number }
    let Number: Int
    let Stage: String // "FlipCard" | "ClozeChoice" | "ApplicationChoice"
    let TargetTag: String
    let SubTypeBadgeVi: String
    let PromptText: String
    let SecondaryClue: String
    let FrontAudioText: String
    let Options: [String]
    let CorrectIndex: Int
    let OptionExplanationsVi: [String]
    let BackHeadline: String
    let BackIpaUk: String
    let BackIpaUs: String
    let BackMeaningVi: String
    let BackExampleEn: String
    let BackExampleVi: String
}

struct IOSQuiz40MatchPair: Codable, Identifiable, Hashable {
    var id: Int { Number }
    let Number: Int
    let TargetTag: String
    let LeftText: String
    let RightText: String
    let ExplanationVi: String
    let ConflictHintVi: String
}

struct IOSQuiz40MatchBoard: Codable, Identifiable, Hashable {
    var id: Int { BoardIndex }
    let BoardIndex: Int
    let StartNumber: Int
    let EndNumber: Int
    let InstructionVi: String
    let Pairs: [IOSQuiz40MatchPair]
}

struct IOSQuiz40Deck: Codable, Identifiable, Hashable {
    var id: String { DeckId }
    let DeckId: String
    let Kind: String // "GrammarLesson" | "OxfordVocabPart"
    let TargetId: String
    let ContentVersion: String
    let Title: String
    let Subtitle: String
    let ExpectedTargets: [String]
    let ChoiceQuestions: [IOSQuiz40ChoiceQuestion]
    let MatchBoards: [IOSQuiz40MatchBoard]

    var totalQuestionCount: Int {
        ChoiceQuestions.count + MatchBoards.reduce(0) { $0 + $1.Pairs.count }
    }
}

struct IOSQuiz40DecksPayload: Decodable {
    let Decks: [IOSQuiz40Deck]
}

struct IOSQuiz40AttemptRecord: Codable, Hashable {
    var deckId: String
    var isTestMode: Bool
    var currentStep: Int = 0
    var choiceAnswers: [Int: Int] = [:]       // questionNumber -> chosenOptionIdx
    var matchedPairs: [Int: String] = [:]     // pairNumber -> chosenRightText
    var isSubmitted: Bool = false
    var bestScore: Int = 0
}

struct IOSQuiz40ProgressState: Codable {
    var attempts: [String: IOSQuiz40AttemptRecord] = [:]
}

/// Offline Catalog for 360 Grammar Pattern Lessons + all 689 Interactive 40-Question Decks (27,560 questions).
final class IOSQuiz40Catalog {
    static let shared = IOSQuiz40Catalog()

    private var patternsByDay: [Int: IOSLessonGrammarBundle] = [:]
    private var grammarDecksByDay: [Int: IOSQuiz40Deck] = [:]
    private var oxfordDecksByPart: [String: IOSQuiz40Deck] = [:]
    private var patternsLoaded = false
    private var grammarQuizLoaded = false
    private var oxfordQuizLoaded = false
    private let lock = NSLock()

    func getPatterns(forDay day: Int) -> IOSLessonGrammarBundle? {
        lock.lock()
        if !patternsLoaded {
            patternsLoaded = true
            if let payload = IOSGzipReader.decodeLearningGzipJSON(IOSGrammarPatternsPayload.self, fileName: "grammar_patterns_360.json.gz") {
                patternsByDay = Dictionary(uniqueKeysWithValues: payload.Lessons.map { ($0.DayNumber, $0) })
            }
        }
        let hit = patternsByDay[day]
        lock.unlock()
        return hit
    }

    func getGrammarDeck(forDay day: Int) -> IOSQuiz40Deck? {
        lock.lock()
        if !grammarQuizLoaded {
            grammarQuizLoaded = true
            if let payload = IOSGzipReader.decodeLearningGzipJSON(IOSQuiz40DecksPayload.self, fileName: "grammar_quiz40_360.json.gz") {
                var map: [Int: IOSQuiz40Deck] = [:]
                for d in payload.Decks {
                    let digits = d.TargetId.filter(\.isNumber)
                    if let n = Int(digits) { map[n] = d }
                }
                grammarDecksByDay = map
            }
        }
        let hit = grammarDecksByDay[day]
        lock.unlock()
        return hit
    }

    func getOxfordDeck(forPartId partId: String) -> IOSQuiz40Deck? {
        lock.lock()
        if !oxfordQuizLoaded {
            oxfordQuizLoaded = true
            if let payload = IOSGzipReader.decodeLearningGzipJSON(IOSQuiz40DecksPayload.self, fileName: "oxford_quiz40_329.json.gz") {
                oxfordDecksByPart = Dictionary(uniqueKeysWithValues: payload.Decks.map { ($0.TargetId.uppercased(), $0) })
            }
        }
        let hit = oxfordDecksByPart[partId.uppercased()]
        lock.unlock()
        return hit
    }
}
