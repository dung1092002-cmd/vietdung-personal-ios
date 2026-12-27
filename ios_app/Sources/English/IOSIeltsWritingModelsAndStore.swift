import Foundation

struct IOSTask1SeriesItem: Codable, Hashable {
    let Name: String
    let Values: [Double]
}

struct IOSTask1PieChartSpec: Codable, Hashable {
    let Subtitle: String
    let SliceLabels: [String]
    let SlicePercentages: [Double]
}

struct IOSTask1TableSpec: Codable, Hashable {
    let Title: String
    let UnitNote: String
    let Columns: [String]
    let Rows: [[String]]
}

struct IOSTask1MapZone: Codable, Hashable {
    let Label: String
    let CompassPos: String
    let X: Double
    let Y: Double
    let W: Double
    let H: Double
    let ChangeKind: String
}

struct IOSTask1ProcessStep: Codable, Identifiable, Hashable {
    var id: Int { StepNo }
    let StepNo: Int
    let StageTitle: String
    let Detail: String
}

struct IOSTask1VisualSpec: Codable, Hashable {
    let TaskId: String
    let VisualType: String
    let ChartTitle: String
    let SubtitleUnit: String
    let YMin: Double
    let YMax: Double
    let YStep: Double
    let XAxisLabel: String
    let YAxisLabel: String
    let Categories: [String]
    let Series: [IOSTask1SeriesItem]
    let Pies: [IOSTask1PieChartSpec]
    let Table: IOSTask1TableSpec?
    let MapYearBefore: String
    let MapYearAfter: String
    let MapBefore: [IOSTask1MapZone]
    let MapAfter: [IOSTask1MapZone]
    let IsCyclicalProcess: Bool
    let ProcessSteps: [IOSTask1ProcessStep]
    let SourceCaptionVi: String
}

struct IOSIeltsTask1PromptItem: Codable, Identifiable, Hashable {
    var id: String { PromptId }
    let PromptId: String
    let LessonId: String
    let DayNumber: Int
    let VisualType: String
    let VisualTypeLabelVi: String
    let SourceBadgeVi: String
    let PromptEn: String
    let Visual: IOSTask1VisualSpec?
    let StrategyGuideVi: String
    let RubricVi: String
    let ModelAnswerEn: String
}

struct IOSIeltsTask2PromptItem: Codable, Identifiable, Hashable {
    var id: String { PromptId }
    let PromptId: String
    let LessonId: String
    let DayNumber: Int
    let EssayTypeCode: String
    let EssayTypeLabelVi: String
    let SourceBadgeVi: String
    let PromptEn: String
    let PlanningGuideVi: String
    let RubricVi: String
    let ModelAnswerEn: String
}

struct IOSIeltsDayWritingBundle: Codable, Identifiable, Hashable {
    var id: String { LessonId }
    let LessonId: String
    let DayNumber: Int
    let Task1: IOSIeltsTask1PromptItem
    let Task2: IOSIeltsTask2PromptItem
}

struct IOSIeltsWritingCatalogPayload: Decodable {
    let SchemaVersion: String
    let Days: [IOSIeltsDayWritingBundle]
}

struct IOSIeltsWritingSlotRecord: Codable, Hashable {
    var slotKey: String
    var lessonId: String
    var dayNumber: Int
    var taskNumber: Int
    var promptId: String
    var draftText: String = ""
    var wordCount: Int = 0
    var elapsedSeconds: Int = 0
    var isCompleted: Bool = false
    var updatedIso: String = ""
}

struct IOSIeltsWritingProfileState: Codable {
    var rememberedIeltsMode: Int? = nil // nil -> first open defaults to 0 (Writing Task 1)!
    var legacyMigrated: Bool = false
    var slots: [String: IOSIeltsWritingSlotRecord] = [:]
    var unclassifiedLegacyDrafts: [Int: String] = [:]
}

/// Offline Catalog & Per-Slot Draft Persistence for all 360 Days of IELTS Academic Writing Task 1 & Task 2.
final class IOSIeltsWritingCatalog {
    static let shared = IOSIeltsWritingCatalog()

    private var byDay: [Int: IOSIeltsDayWritingBundle] = [:]
    private var loaded = false
    private let lock = NSLock()

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true
        if let payload = IOSGzipReader.decodeLearningGzipJSON(IOSIeltsWritingCatalogPayload.self, fileName: "ielts_writing_360.json.gz") {
            byDay = Dictionary(uniqueKeysWithValues: payload.Days.map { ($0.DayNumber, $0) })
        }
    }

    func bundle(forDay day: Int) -> IOSIeltsDayWritingBundle? {
        ensureLoaded()
        return byDay[day]
    }

    /// Strictly validates that Task 1's visual matches PromptId and contains complete data (never showing another day's chart).
    static func validateVisual(_ item: IOSIeltsTask1PromptItem?) -> (ok: Bool, errorVi: String) {
        guard let item else { return (false, "Chưa tải được dữ liệu đề Writing Task 1 cho ngày này.") }
        guard let v = item.Visual else {
            return (false, "Mã đề \(item.PromptId): Thiếu dữ liệu hình minh họa (đề chưa đủ điều kiện).")
        }
        guard v.TaskId.caseInsensitiveCompare(item.PromptId) == .orderedSame else {
            return (false, "Mã đề \(item.PromptId): Mã hình (\(v.TaskId)) không khớp mã đề — đã chặn hiển thị nhầm hình.")
        }
        guard !v.ChartTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return (false, "Mã đề \(item.PromptId): Hình thiếu tiêu đề bắt buộc.")
        }
        let okData: Bool
        switch v.VisualType {
        case "GroupedBar", "LineGraph":
            okData = v.Categories.count >= 2 && !v.Series.isEmpty && v.Series.allSatisfy { $0.Values.count == v.Categories.count } && v.YMax > v.YMin
        case "PiePair":
            okData = v.Pies.count >= 2 && v.Pies.allSatisfy { $0.SliceLabels.count >= 2 && $0.SliceLabels.count == $0.SlicePercentages.count }
        case "DataTable":
            okData = (v.Table?.Columns.count ?? 0) >= 2 && (v.Table?.Rows.count ?? 0) >= 2
        case "MixedChart":
            okData = v.Categories.count >= 2 && !v.Series.isEmpty && (!v.Pies.isEmpty || (v.Table?.Rows.count ?? 0) >= 2)
        case "MapBeforeAfter":
            okData = v.MapBefore.count >= 3 && v.MapAfter.count >= 3
        case "ProcessDiagram":
            okData = v.ProcessSteps.count >= 4
        default:
            okData = false
        }
        return okData ? (true, "") : (false, "Mã đề \(item.PromptId): Dữ liệu cấu trúc hình (\(v.VisualType)) chưa đủ trục/nhãn — đề chưa đủ điều kiện.")
    }

    static func countWords(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    static func makeSlotKey(lessonId: String, taskNumber: Int, promptId: String) -> String {
        "\(lessonId)__T\(taskNumber)__\(promptId)"
    }

    static func classifyLegacyDraft(_ text: String) -> Int {
        let low = text.lowercased()
        let t1Markers = ["bar chart", "line graph", "pie chart", "the table", "the diagram", "the map", "overall,", "percentage"]
        let t2Markers = ["in my opinion", "i agree", "i disagree", "in conclusion", "to conclude", "both views", "governments should"]
        let s1 = t1Markers.filter { low.contains($0) }.count
        let s2 = t2Markers.filter { low.contains($0) }.count
        if s1 > s2 && s1 >= 1 { return 1 }
        if s2 > s1 && (s2 >= 1 || countWords(text) >= 210) { return 2 }
        return 0 // Keep safe unclassified copy instead of blindly assigning to Task 2!
    }
}
