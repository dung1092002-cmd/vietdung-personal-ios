import Foundation

enum IOSOxfordRecallGrade: Int, Codable {
    case wrongOrPeeked = 0   // Reset stage to 1, due tomorrow (+1d) in VN time
    case hardUnprompted = 1  // Early check (+1 or +2 days)
    case goodUnprompted = 2  // Advance along +1, +3, +7, +14, +30, +60 horizons
}

struct IOSOxfordCardSrsState: Codable, Hashable, Identifiable {
    var id: String
    var firstLearnedDay: String
    var lastReviewedDay: String
    var dueDay: String
    var stage: Int              // 0=Introduced, 1=+1d, 2=+3d, 3=+7d, 4=+14d, 5=+30d, 6=+60d
    var lapseCount: Int = 0
    var firstTryTested: Bool = false
    var firstTryPassedUnprompted: Bool = false
    var retainedAt30Days: Bool = false
    var usedInContext: Bool = false
    var lastAnswerToken: String = ""
}

struct IOSOxfordMemorySummary: Equatable {
    let encounteredCount: Int
    let unpromptedRecalledCount: Int
    let dueTodayCount: Int
    let overdueCount: Int
    let usedInContextCount: Int
    let retained30DaysCount: Int

    var totalDueCount: Int { dueTodayCount + overdueCount }
}

struct IOSOxfordCourseState: Codable {
    var schemaVersion: Int = 2
    var isActivated: Bool = false // User chooses pace before activation; never auto-activated by opening tab!
    var plan: IOSOxfordPacePlan = .steady30
    var showDay90Milestone: Bool = true
    var startLessonDay: Int = 1
    var activeSessionNumber: Int = 1
    var preferredAccent: String = "UK"
    var activePartId: String = ""
    var sessionLoadChoices: [Int: IOSOxfordLoadChoice] = [:]
    var lockedSessionWordIds: [Int: [String]] = [:]
    var cards: [String: IOSOxfordCardSrsState] = [:]
    var completedSessions: Set<Int> = []
}

/// Exact Vietnam-timezone (UTC+7) Spaced Repetition Engine matching v2/Desktop/OxfordSrsEngine.cs + v1 migration.
enum IOSOxfordSrsEngine {
    private static let stepDeltas = [1, 1, 2, 4, 7, 16, 30]
    private static let vnTimeZone = TimeZone(secondsFromGMT: 7 * 3600)!

    private static func makeFormatter() -> DateFormatter {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = vnTimeZone
        f.dateFormat = "yyyy-MM-dd"
        return f
    }

    static func vnTodayKey(now: Date = Date()) -> String {
        makeFormatter().string(from: now)
    }

    static func addDays(_ dayKey: String, delta: Int) -> String {
        let f = makeFormatter()
        guard let d = f.date(from: dayKey) else { return vnTodayKey() }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = vnTimeZone
        let target = cal.date(byAdding: .day, value: delta, to: d) ?? d
        return f.string(from: target)
    }

    static func daysBetween(from startKey: String, to endKey: String) -> Int {
        let f = makeFormatter()
        guard let s = f.date(from: startKey), let e = f.date(from: endKey) else { return 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = vnTimeZone
        return cal.dateComponents([.day], from: s, to: e).day ?? 0
    }

    static func markIntroduced(_ state: inout IOSOxfordCourseState, wordId: String, todayVn: String) {
        let wid = wordId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wid.isEmpty, state.cards[wid] == nil else { return }
        state.cards[wid] = IOSOxfordCardSrsState(
            id: wid,
            firstLearnedDay: todayVn,
            lastReviewedDay: todayVn,
            dueDay: addDays(todayVn, delta: 1),
            stage: 1
        )
    }

    @discardableResult
    static func recordRecall(
        _ state: inout IOSOxfordCourseState,
        wordId: String,
        grade: IOSOxfordRecallGrade,
        todayVn: String,
        answerToken: String,
        isFirstAttemptInSession: Bool = true
    ) -> Bool {
        let wid = wordId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wid.isEmpty else { return false }
        if state.cards[wid] == nil {
            markIntroduced(&state, wordId: wid, todayVn: todayVn)
        }
        guard var card = state.cards[wid] else { return false }
        if !answerToken.isEmpty && card.lastAnswerToken == answerToken { return false }

        card.lastAnswerToken = answerToken
        if isFirstAttemptInSession && !card.firstTryTested && daysBetween(from: card.firstLearnedDay, to: todayVn) > 0 {
            card.firstTryTested = true
            card.firstTryPassedUnprompted = (grade == .goodUnprompted || grade == .hardUnprompted)
        }

        switch grade {
        case .wrongOrPeeked:
            card.lapseCount += 1
            card.stage = 1
            card.lastReviewedDay = todayVn
            card.dueDay = addDays(todayVn, delta: 1)
        case .hardUnprompted:
            let early = card.stage <= 2 ? 1 : 2
            card.lastReviewedDay = todayVn
            card.dueDay = addDays(todayVn, delta: early)
        case .goodUnprompted:
            let nextStage = min(6, max(1, card.stage + 1))
            let delta = stepDeltas[nextStage]
            card.stage = nextStage
            card.lastReviewedDay = todayVn
            card.dueDay = addDays(todayVn, delta: delta)
            if daysBetween(from: card.firstLearnedDay, to: todayVn) >= 30 {
                card.retainedAt30Days = true
            }
        }
        state.cards[wid] = card
        return true
    }

    static func dueQueue(_ state: IOSOxfordCourseState, todayVn: String) -> [IOSOxfordCardSrsState] {
        state.cards.values
            .filter { !$0.dueDay.isEmpty && daysBetween(from: $0.dueDay, to: todayVn) >= 0 }
            .sorted { a, b in
                let aOver = daysBetween(from: a.dueDay, to: todayVn)
                let bOver = daysBetween(from: b.dueDay, to: todayVn)
                if (aOver > 0) != (bOver > 0) { return aOver > 0 }
                if aOver != bOver { return aOver > bOver }
                if a.lapseCount != b.lapseCount { return a.lapseCount > b.lapseCount }
                return a.id < b.id
            }
    }

    static func summarize(_ state: IOSOxfordCourseState, todayVn: String) -> IOSOxfordMemorySummary {
        var recalled = 0, dueToday = 0, overdue = 0, used = 0, ret30 = 0
        for c in state.cards.values {
            if c.stage >= 2 || c.firstTryPassedUnprompted { recalled += 1 }
            if c.usedInContext { used += 1 }
            if c.retainedAt30Days { ret30 += 1 }
            if !c.dueDay.isEmpty {
                let diff = daysBetween(from: c.dueDay, to: todayVn)
                if diff > 0 { overdue += 1 }
                else if diff == 0 { dueToday += 1 }
            }
        }
        return IOSOxfordMemorySummary(
            encounteredCount: state.cards.count,
            unpromptedRecalledCount: recalled,
            dueTodayCount: dueToday,
            overdueCount: overdue,
            usedInContextCount: used,
            retained30DaysCount: ret30
        )
    }

    /// Migrates v2.9.0 oxford-srs.v1.json into oxford-course.v2.json without losing or duplicating any card.
    static func migrateFromLegacyV1(_ legacy: IOSLegacyOxfordSrsStateV1, currentLessonDay: Int, todayVn: String) -> IOSOxfordCourseState {
        var next = IOSOxfordCourseState()
        let hasCards = !legacy.cards.isEmpty
        next.isActivated = hasCards // Only auto-activate if user already started studying cards in v1!
        next.plan = legacy.planCode == "B" ? .sprint90 : .steady30
        next.showDay90Milestone = (legacy.planCode != "B")
        next.startLessonDay = 1
        next.activeSessionNumber = 1
        if legacy.halfLoadMode && hasCards {
            next.sessionLoadChoices[1] = .halfNewToday
        }
        for (wid, old) in legacy.cards {
            let stg = min(6, max(1, old.stage + 1))
            let remOffset = max(0, old.dueDayOffset - max(1, currentLessonDay))
            next.cards[wid] = IOSOxfordCardSrsState(
                id: wid,
                firstLearnedDay: todayVn,
                lastReviewedDay: todayVn,
                dueDay: addDays(todayVn, delta: remOffset),
                stage: stg,
                lapseCount: old.lapses,
                firstTryTested: old.correctStreak > 0,
                firstTryPassedUnprompted: old.correctStreak > 0
            )
        }
        return next
    }
}
