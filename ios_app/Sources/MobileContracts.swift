import Foundation

// =========================================================================
// SHARED CONTRACTS MATCHING PC C# SERIALIZER (CONST-10, CONST-13)
// =========================================================================

struct LedgerTransactionDto: Codable, Identifiable {
    var Id: String
    var OwnerId: String
    var DateKey: String
    var CreatedAtUtc: String
    var UpdatedAtUtc: String
    var Account: Int          // 0=Cash, 1=VCB, 2=MB, 3=Other
    var TargetAccount: Int
    var Direction: Int        // 0=Expense, 1=Income, 2=Transfer
    var AmountVnd: Int64
    var ReportedBalanceAfterVnd: Int64?
    var MaskedAccountNumber: String
    var Category: String
    var Note: String
    var Source: String
    var ReferenceCode: String
    var DedupSha256: String
    var Status: Int           // 0=PendingConfirm, 1=Confirmed, 2=Archived
    var IsDeleted: Bool
    var Version: Int

    var id: String { Id }

    var accountLabel: String {
        switch Account {
        case 1: return "VCB"
        case 2: return "MB Bank"
        case 0: return "Tiền mặt"
        default: return "Ngân hàng"
        }
    }
}

struct DeviceSyncEnvelopeDto: Codable {
    var Format: String
    var DeviceId: String
    var Sequence: Int64
    var ExportedAtUtc: String
    var OtaBundleVersion: String
    var Transactions: [LedgerTransactionDto]
    var OpeningBalances: [String: Int64]
    var MasteredTerms: [String]
    var CompletedLessons: [String]
}

struct SignedOtaBundleDto: Codable {
    var Version: String
    var PublishedAtUtc: String
    var HtmlPayload: String
    var HmacSha256Hex: String
}

struct QrPairingPayloadDto: Codable {
    let v: Int
    let pc: String
    let pin: String
    let cloudKey: String
    let otaSecret: String
    let lan: String
    let ts: String
}

// =========================================================================
// STANDALONE LEARNING SEED MODELS (360 ENGLISH LESSONS + 60 PIANO LESSONS)
// =========================================================================

struct SeedVocabWord: Codable, Identifiable {
    var id: String { term }
    let term: String
    let ipa: String?
    let pos: String?
    let cefr: String?
    let meaningVi: String
    let detailedExplanation: String?
    let exampleEn: String
    let exampleVi: String?
}

struct SeedDayVocab: Codable {
    let day: Int
    var words: [SeedVocabWord]
}

struct SeedGlossaryItem: Codable {
    let term: String
    let meaningVi: String
}

struct SeedPaperItem: Codable, Identifiable {
    let id: String
    let category: String
    let titleEn: String
    let titleVi: String
    let journal: String
    let paragraphsEn: [String]
    let paragraphsVi: [String]
    let glossary: [SeedGlossaryItem]?
}

struct SeedQuizItem: Codable {
    let q: String
    let opts: [String]
    let ans: String
    let exp: String
}

struct SeedEnglishLesson: Codable, Identifiable {
    let id: String
    let day: Int
    let phaseIndex: Int?
    let phaseTitle: String?
    let title: String
    let goal: String
    let standardTag: String?
    let theory: String
    let readingTitle: String?
    let readingBody: String?
    let listeningTitle: String?
    let listeningTranscript: String?
    let practicePrompt: String?
    let modelAnswer: String?
    let quizzes: [SeedQuizItem]?
}

struct SeedPianoLesson: Codable, Identifiable {
    let id: String
    let day: Int
    let phaseIndex: Int?
    let phaseTitle: String?
    let title: String
    let goal: String
    let source: String
    let standardTag: String?
    let formulaSheet: String?
    let theory: String
    let practicePrompt: String?
    let modelAnswer: String?
    let rubric: String?
    let vocabs: [SeedVocabWord]?
    let quizzes: [SeedQuizItem]?
}

struct StandaloneSeedRoot: Codable {
    let version: String
    var vocabDays: [SeedDayVocab]
    var englishLessons: [SeedEnglishLesson]?
    var papers: [SeedPaperItem]
    var pianoLessons: [SeedPianoLesson]
}

struct MobileDictSense: Identifiable {
    let id = UUID()
    let pos: String
    let defEn: String
    let meaningVi: String
    let exampleEn: String
    let exampleVi: String
}

struct MobileDictEntry {
    let headword: String
    let ipa: String
    let pos: String
    let cefr: String
    let senses: [MobileDictSense]
}
