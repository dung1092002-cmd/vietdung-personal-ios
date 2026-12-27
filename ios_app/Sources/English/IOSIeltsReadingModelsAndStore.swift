import Foundation

struct IOSReadingParagraph: Codable, Hashable {
    let Label: String
    let TextEn: String
    let TranslationVi: String
    let CefrScaffoldVi: String?
}

struct IOSReadingWordLink: Codable, Hashable {
    let WordId: String
    let Term: String
    let SurfaceForm: String
    let ParagraphId: String
    let ContextualMeaningVi: String
}

struct IOSReadingQuestionGroup: Codable, Identifiable, Hashable {
    var id: String { GroupId }
    let GroupId: String
    let QuestionType: String
    let TitleVi: String
    let InstructionEn: String
    let StartNumber: Int
    let EndNumber: Int
    let MaxWords: Int?
    let SharedOptions: [String]?
    let SummaryTemplateEn: String?
}

struct IOSReadingQuestionItem: Codable, Identifiable, Hashable {
    var id: Int { Number }
    let Number: Int
    let QuestionType: String
    let PromptEn: String
    let Options: [String]?
    let AcceptedAnswers: [String]
    let RequiredSelectionCount: Int?
    let MaxWords: Int?
    let EvidenceParagraph: String?
    let EvidenceQuoteEn: String?
    let ParaphraseNoteVi: String?
    let ExplanationVi: String?
    let NotGivenMissingInfoVi: String?
}

struct IOSReadingPassage: Codable, Identifiable, Hashable {
    var id: String { PassageId }
    let PassageId: String
    let PassageNumber: Int
    let TitleEn: String
    let SubtitleVi: String
    let TopicCode: String
    let PartId: String
    let PartNumber: Int
    let TotalPartsInTopic: Int
    let CefrBand: String
    let SourceVerificationNote: String
    let Paragraphs: [IOSReadingParagraph]
    let WordLinks: [IOSReadingWordLink]?
    let QuestionGroups: [IOSReadingQuestionGroup]
    let Questions: [IOSReadingQuestionItem]
}

struct IOSTopicReadingsPayload: Decodable {
    let Passages: [IOSReadingPassage]
}

struct IOSReadingTestItem: Codable, Identifiable, Hashable {
    var id: String { TestId }
    let TestId: String
    let ContentVersion: String
    let Category: String
    let LabelBadgeVi: String
    let Title: String
    let SubtitleVi: String
    let Publisher: String
    let SourceUrl: String
    let CheckedDate: String
    let TopicCode: String
    let PartId: String
    let DurationMinutes: Int
    let IsPlayableOffline: Bool
    let HasOfficialAnswerKey: Bool
    let IsPastExamVerified: Bool
    let AccessRequirementVi: String
    let LicenseNoteVi: String
    let DuplicateOfId: String
    let Passages: [IOSReadingPassage]
    let DeclaredPassageCount: Int?
    let DeclaredQuestionCount: Int?

    var totalQuestions: Int {
        Passages.isEmpty ? (DeclaredQuestionCount ?? 0) : Passages.reduce(0) { $0 + $1.Questions.count }
    }
    var isPlayable: Bool { IsPlayableOffline && HasOfficialAnswerKey && !Passages.isEmpty }
}

struct IOSReadingSourceCatalogRow: Codable, Identifiable, Hashable {
    var id: String { SourceId }
    let SourceId: String
    let Title: String
    let Publisher: String
    let OriginalUrl: String
    let CheckedDate: String
    let DocumentTypeVi: String
    let PassageCount: Int
    let QuestionCount: Int
    let HasOfficialAnswerKey: Bool
    let AccessStatusVi: String
}

struct IOSOfficialReadingBundle: Decodable {
    let Items: [IOSReadingTestItem]
    let SourceCatalog: [IOSReadingSourceCatalogRow]
}

struct IOSReadingAttemptHistoryEntry: Codable, Identifiable, Hashable {
    let id: String
    let testId: String
    let title: String
    let mode: String
    let score: Int
    let total: Int
    let submittedIso: String
}

struct IOSReadingInFlightSession: Codable {
    var testId: String
    var isExamMode: Bool
    var deadlineEpoch: Double?
    var answers: [Int: String] = [:]
    var flagged: Set<Int> = []
    var isSubmitted: Bool = false
}

struct IOSReadingProgressState: Codable {
    var activeSessions: [String: IOSReadingInFlightSession] = [:]
    var history: [IOSReadingAttemptHistoryEntry] = []
}

/// Offline IELTS Academic Reading Store (329 Oxford Topic Passages + Official IDP Full Tests & Rights Catalog).
final class IOSIeltsReadingCatalog {
    static let shared = IOSIeltsReadingCatalog()

    private(set) var topicPassagesByPart: [String: IOSReadingPassage] = [:]
    private(set) var officialItems: [IOSReadingTestItem] = []
    private(set) var sourceCatalog: [IOSReadingSourceCatalogRow] = []
    private var loaded = false
    private let lock = NSLock()

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true

        if let tp = IOSGzipReader.decodeLearningGzipJSON(IOSTopicReadingsPayload.self, fileName: "oxford_topic_readings.json.gz") {
            topicPassagesByPart = Dictionary(uniqueKeysWithValues: tp.Passages.map { ($0.PartId.uppercased(), $0) })
        }
        if let off = IOSGzipReader.decodeLearningGzipJSON(IOSOfficialReadingBundle.self, fileName: "ielts_reading_official.json.gz") {
            officialItems = off.Items
            sourceCatalog = off.SourceCatalog
        }
    }

    func makeTopicTest(partId: String) -> IOSReadingTestItem? {
        ensureLoaded()
        guard let p = topicPassagesByPart[partId.uppercased()] else { return nil }
        return IOSReadingTestItem(
            TestId: "TOPIC_\(p.PartId)", ContentVersion: "v1.0", Category: "OxfordTopicPractice",
            LabelBadgeVi: "Bài đọc theo chủ đề Oxford", Title: p.TitleEn, SubtitleVi: p.SubtitleVi,
            Publisher: "Việt Dũng Academic Studio", SourceUrl: "", CheckedDate: "2026-12-27",
            TopicCode: p.TopicCode, PartId: p.PartId, DurationMinutes: 20,
            IsPlayableOffline: true, HasOfficialAnswerKey: true, IsPastExamVerified: false,
            AccessRequirementVi: "Ngoại tuyến 100%", LicenseNoteVi: "Biên soạn phủ 100% từ mới của phần học",
            DuplicateOfId: "", Passages: [p], DeclaredPassageCount: 1, DeclaredQuestionCount: p.Questions.count
        )
    }

    static func isQuestionCorrect(_ q: IOSReadingQuestionItem, userRaw: String) -> Bool {
        let normUser = normalizeAnswer(userRaw)
        guard !normUser.isEmpty else { return false }
        for acc in q.AcceptedAnswers {
            let normAcc = normalizeAnswer(acc)
            if normUser == normAcc { return true }
            if let firstToken = normAcc.split(separator: " ").first, normAcc.count <= 3 || q.Options != nil {
                if normUser == String(firstToken) || normUser.hasPrefix(String(firstToken) + " ") { return true }
            }
        }
        return false
    }

    private static func normalizeAnswer(_ s: String) -> String {
        let low = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: ".", with: "")
        if low == "t" { return "true" }
        if low == "f" { return "false" }
        if low == "ng" { return "not given" }
        if low == "y" { return "yes" }
        if low == "n" { return "no" }
        return low.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
