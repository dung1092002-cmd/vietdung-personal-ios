import Foundation

struct StudyChartDayPoint: Identifiable, Equatable {
    var id: String { dayKey }
    let dayKey: String      // yyyy-MM-dd (UTC+7)
    let shortLabel: String  // dd/MM
    let isToday: Bool
    let englishLessonsCount: Int
    let pianoLessonsCount: Int
    let pianoTakesCount: Int
    let masteredWordsCount: Int
    let essayDraftsCount: Int

    var lessonsCompleted: Int { englishLessonsCount + pianoLessonsCount }
    var activitiesCount: Int { pianoTakesCount + masteredWordsCount + essayDraftsCount }
    var totalUnits: Int { lessonsCompleted + activitiesCount }
}

struct StudyChartWindowSummary: Equatable {
    let windowDays: Int
    let points: [StudyChartDayPoint]
    let totalLessons: Int
    let totalActivities: Int
    let activeDaysCount: Int
    let dailyGoalTarget: Int?
    let goalAchievementPercent: Double? // nil when dailyGoalTarget == nil or <= 0 (zero-division safe)
    let previousWindowUnits: Int
    let trendDeltaUnits: Int
    let trendPercent: Double?           // nil when previousWindowUnits == 0 (zero-division safe)
    let hasLegacyUntimedProgress: Bool

    var totalUnits: Int { totalLessons + totalActivities }
}

/// Pure Domain 7/30-Day Study Activity Engine (Vietnam UTC+7 calendar, includes zero days, never fabricates legacy dates).
enum StudyChartLogic {
    private static let vnTimeZone = TimeZone(secondsFromGMT: 7 * 3600)!

    static func vietnamCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = vnTimeZone
        return cal
    }

    static func dayKey(from date: Date, calendar: Calendar = vietnamCalendar()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func shortDayLabel(_ dayKey: String) -> String {
        let parts = dayKey.split(separator: "-")
        guard parts.count == 3 else { return dayKey }
        return "\(parts[2])/\(parts[1])"
    }

    static func evaluate(
        progress: PersistedStudyProgress,
        pianoTakes: [PianoTakeRecord],
        windowDays: Int,
        now: Date = Date()
    ) -> StudyChartWindowSummary {
        let span = windowDays == 30 ? 30 : 7
        let cal = vietnamCalendar()
        let todayStart = cal.startOfDay(for: now)
        let todayKey = dayKey(from: todayStart, calendar: cal)

        let isoPrimary = ISO8601DateFormatter()
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var takesByDay: [String: Int] = [:]
        var seenTakeIds: Set<String> = []
        for take in pianoTakes {
            guard !take.id.isEmpty, seenTakeIds.insert(take.id).inserted else { continue }
            let rawUtc = take.recordedAtUtc
            if let dt = isoFractional.date(from: rawUtc) ?? isoPrimary.date(from: rawUtc) {
                let k = dayKey(from: dt, calendar: cal)
                takesByDay[k, default: 0] += 1
            }
        }

        func buildPoint(offsetFromToday: Int) -> StudyChartDayPoint {
            let d = cal.date(byAdding: .day, value: -offsetFromToday, to: todayStart) ?? todayStart
            let k = dayKey(from: d, calendar: cal)
            let rec = progress.dailyActivity[k]
            return StudyChartDayPoint(
                dayKey: k,
                shortLabel: shortDayLabel(k),
                isToday: k == todayKey,
                englishLessonsCount: rec?.englishDays.count ?? 0,
                pianoLessonsCount: rec?.pianoLessons.count ?? 0,
                pianoTakesCount: takesByDay[k] ?? 0,
                masteredWordsCount: rec?.masteredWords.count ?? 0,
                essayDraftsCount: rec?.essayDays.count ?? 0
            )
        }

        let currentPoints = (0..<span).reversed().map { buildPoint(offsetFromToday: $0) }
        let prevUnits = (span..<(span * 2)).map { buildPoint(offsetFromToday: $0).totalUnits }.reduce(0, +)

        let totalLessons = currentPoints.map(\.lessonsCompleted).reduce(0, +)
        let totalActs = currentPoints.map(\.activitiesCount).reduce(0, +)
        let curUnits = totalLessons + totalActs
        let activeDays = currentPoints.filter { $0.totalUnits > 0 }.count

        let validGoal = (progress.dailyGoalTarget ?? 0) > 0 ? progress.dailyGoalTarget : nil
        let goalPct: Double?
        if let g = validGoal, g > 0 {
            let targetWindowTotal = g * span
            goalPct = targetWindowTotal > 0 ? (Double(curUnits) * 100.0 / Double(targetWindowTotal)) : nil
        } else {
            goalPct = nil
        }

        let delta = curUnits - prevUnits
        let trendPct: Double? = prevUnits > 0 ? (Double(delta) * 100.0 / Double(prevUnits)) : nil

        let legacyTotal = progress.completedEnglishDays.count + progress.completedPianoDays.count + progress.masteredTerms.count
        let hasLegacy = curUnits == 0 && legacyTotal > 0

        return StudyChartWindowSummary(
            windowDays: span,
            points: currentPoints,
            totalLessons: totalLessons,
            totalActivities: totalActs,
            activeDaysCount: activeDays,
            dailyGoalTarget: validGoal,
            goalAchievementPercent: goalPct,
            previousWindowUnits: prevUnits,
            trendDeltaUnits: delta,
            trendPercent: trendPct,
            hasLegacyUntimedProgress: hasLegacy
        )
    }
}
