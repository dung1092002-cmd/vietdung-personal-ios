import Foundation

enum IOSOxfordPacePlan: String, Codable, CaseIterable {
    case steady30 = "Steady30" // Nhịp A: 6 buổi × 30 từ + Buổi 7 chuyên ôn (Mốc C ở Buổi 90 = 2.340 từ, tổng 117 buổi)
    case sprint90 = "Sprint90" // Nhịp B: 5 buổi × 40 từ + Buổi 6 chuyên ôn (Hoàn thành trong 90 buổi)

    var cycleLength: Int { self == .steady30 ? 7 : 6 }
    var baseQuota: Int { self == .steady30 ? 30 : 40 }
    var shortLabelVi: String { self == .steady30 ? "Nhịp A (30 từ/buổi)" : "Nhịp B (40 từ/buổi · 90 ngày)" }
}

enum IOSOxfordLoadChoice: String, Codable, CaseIterable {
    case keepPlan = "KeepPlan"
    case halfNewToday = "HalfNewToday"
    case reviewFirstPauseNew = "ReviewFirstPauseNew"
}

struct IOSOxfordSessionPartSlice: Identifiable, Hashable {
    var id: String { "\(partId)_\(startOffsetInPart)" }
    let partId: String
    let topicCode: String
    let topicVi: String
    let topicEn: String
    let partNumber: Int
    let totalPartsInTopic: Int
    let situationVi: String
    let sliceWordIds: [String]
    let fullPartWordCount: Int
    let startOffsetInPart: Int
    let isContinuation: Bool

    var displayTitle: String { totalPartsInTopic <= 1 ? topicVi : "\(topicVi) · Phần \(partNumber)" }
    var isPartialOfFullPart: Bool { sliceWordIds.count < fullPartWordCount }
}

struct IOSOxfordSessionSlot: Identifiable, Hashable {
    var id: Int { sessionNumber }
    let sessionNumber: Int
    let mappedLessonDay: Int
    let mappedLessonId: String
    let topicVi: String
    let isReviewOnly: Bool
    let isFinalSummary: Bool
    let newWordIds: [String]
    let partSlices: [IOSOxfordSessionPartSlice]
    let cumulativeIntroduced: Int
}

/// Exact 1:1 Swift port of v2/Desktop/OxfordScheduleEngine.cs (identical Word IDs, Part Slices, Carryover & Review Days).
enum IOSOxfordScheduleEngine {
    private static let lessonDomains18: [String] = [
        "Daily Life & Routines (Đời sống & Thói quen hằng ngày)", "Family, Friends & Relationships (Gia đình, Bạn bè & Mối quan hệ)",
        "Home, Housing & Architecture (Nhà ở, Kiến trúc & Không gian sống)", "Food, Nutrition & Culinary Culture (Ẩm thực, Dinh dưỡng & Văn hóa ăn uống)",
        "Health, Fitness & Medicine (Sức khỏe, Thể chất & Y tế cộng đồng)", "Travel, Transport & Tourism (Du lịch, Giao thông & Khám phá)",
        "Education, School & University (Giáo dục, Học thuật & Đại học)", "Work, Career & Employment (Công việc, Sự nghiệp & Môi trường làm việc)",
        "Money, Finance & Economy (Tài chính cá nhân, Kinh doanh & Kinh tế)", "Shopping, Consumer & Lifestyle (Mua sắm, Tiêu dùng & Phong cách sống)",
        "Environment, Nature & Climate (Môi trường, Đa dạng sinh học & Khí hậu)", "Science, Research & Discovery (Khoa học, Nghiên cứu & Khám phá)",
        "Digital Technology, Internet & AI (Công nghệ số, Internet & Trí tuệ nhân tạo)", "Media, News & Communication (Truyền thông, Báo chí & Giao tiếp)",
        "Society, Law & Public Policy (Xã hội, Pháp luật & Chính sách cộng đồng)", "Art, Music, Literature & Culture (Nghệ thuật, Âm nhạc, Văn học & Di sản)",
        "Cities, Urbanization & Community (Đô thị hóa, Không gian công cộng & Cộng đồng)", "Psychology, Emotions & Critical Thinking (Tâm lý học, Động lực & Tư duy phản biện)"
    ]

    private static let lessonDomainAffinity: [(keyword: String, domains: [String])] = [
        ("Daily Life", ["Daily Life", "Home", "Food"]), ("Family", ["Family", "Daily Life", "Psychology"]),
        ("Home", ["Home", "Daily Life", "Cities"]), ("Food", ["Food", "Shopping", "Daily Life"]),
        ("Health", ["Health", "Food", "Psychology"]), ("Travel", ["Travel", "Cities", "Environment"]),
        ("Education", ["Education", "Science", "Media"]), ("Work", ["Work", "Money", "Education"]),
        ("Money", ["Money", "Shopping", "Work"]), ("Shopping", ["Shopping", "Money", "Food"]),
        ("Environment", ["Environment", "Science", "Travel"]), ("Science", ["Science", "Digital Technology", "Environment"]),
        ("Digital Technology", ["Digital Technology", "Science", "Media"]), ("Media", ["Media", "Digital Technology", "Art"]),
        ("Society", ["Society", "Cities", "Work"]), ("Art", ["Art", "Media", "Society"]),
        ("Cities", ["Cities", "Home", "Travel"]), ("Psychology", ["Psychology", "Family", "Health"])
    ]

    static func lessonTopicDomain(forDay day: Int) -> String {
        guard day >= 1 && day <= 360 else { return "" }
        return lessonDomains18[(day - 1) % lessonDomains18.count]
    }

    static func buildSchedule(
        orderedParts: [IOSOxfordTopicPart], validWordIds: Set<String>, plan: IOSOxfordPacePlan,
        startLessonDay: Int = 1, preKnownIds: Set<String> = [],
        sessionLoadChoices: [Int: IOSOxfordLoadChoice] = [:], lockedSessionIds: [Int: [String]] = [:]
    ) -> [IOSOxfordSessionSlot] {
        let safeStart = max(1, startLessonDay)
        let eligibleSet = validWordIds.subtracting(preKnownIds)
        if eligibleSet.isEmpty && lockedSessionIds.isEmpty {
            return [makeSlot(session: 1, lessonDay: safeStart, isReview: true, isFinal: true, wordIds: [], slices: [], cumulative: 0)]
        }

        let filteredParts: [IOSOxfordTopicPart] = orderedParts.compactMap { p in
            let valid = p.wordIds.filter { validWordIds.contains($0) }
            guard !valid.isEmpty else { return nil }
            return valid.count == p.wordIds.count ? p : IOSOxfordTopicPart(partId: p.partId, topicCode: p.topicCode, topicVi: p.topicVi, topicEn: p.topicEn, partNumber: p.partNumber, totalPartsInTopic: p.totalPartsInTopic, situationVi: p.situationVi, primaryCefr: p.primaryCefr, lessonDomainHint: p.lessonDomainHint, wordIds: valid)
        }
        let partById = Dictionary(uniqueKeysWithValues: filteredParts.map { ($0.partId, $0) })
        var wordToPartId: [String: String] = [:]
        for p in filteredParts { for wid in p.wordIds { wordToPartId[wid] = p.partId } }

        var introduced = preKnownIds
        var partialCarryIds = filteredParts.filter { p in
            p.wordIds.contains(where: { preKnownIds.contains($0) }) && p.wordIds.contains(where: { eligibleSet.contains($0) && !introduced.contains($0) })
        }.map(\.partId)

        var schedule: [IOSOxfordSessionSlot] = []
        var session = 0, introducedFromPool = 0
        var activeCarryPartId: String? = nil

        while true {
            session += 1
            let lessonDay = safeStart + session - 1

            if let locked = lockedSessionIds[session] {
                var cleanLocked: [String] = []
                for wid in locked where validWordIds.contains(wid) && !introduced.contains(wid) {
                    introduced.insert(wid); cleanLocked.append(wid)
                }
                introducedFromPool += cleanLocked.count
                let projected = projectSlices(wordIds: cleanLocked, partById: partById, wordToPartId: wordToPartId)
                for sl in projected {
                    if let lp = partById[sl.partId], lp.wordIds.contains(where: { eligibleSet.contains($0) && !introduced.contains($0) }) {
                        partialCarryIds.append(sl.partId)
                    }
                }
                schedule.append(makeSlot(session: session, lessonDay: lessonDay, isReview: cleanLocked.isEmpty, isFinal: false, wordIds: cleanLocked, slices: projected, cumulative: introducedFromPool))
                continue
            }

            let remaining = eligibleSet.subtracting(introduced).count
            if remaining == 0 {
                schedule.append(makeSlot(session: session, lessonDay: lessonDay, isReview: true, isFinal: true, wordIds: [], slices: [], cumulative: introducedFromPool))
                break
            }

            let choice = sessionLoadChoices[session] ?? .keepPlan
            if (session % plan.cycleLength) == 0 || choice == .reviewFirstPauseNew {
                schedule.append(makeSlot(session: session, lessonDay: lessonDay, isReview: true, isFinal: false, wordIds: [], slices: [], cumulative: introducedFromPool))
                continue
            }

            let fullWant = min(plan.baseQuota, remaining)
            let want = choice == .halfNewToday ? (fullWant + 1) / 2 : fullWant
            var picked: [String] = []
            var slices: [IOSOxfordSessionPartSlice] = []
            let topicDomain = lessonTopicDomain(forDay: lessonDay)

            while picked.count < want {
                var chosen: IOSOxfordTopicPart? = nil
                if let carryId = activeCarryPartId, let cp = partById[carryId], cp.wordIds.contains(where: { eligibleSet.contains($0) && !introduced.contains($0) }) {
                    chosen = cp
                } else {
                    activeCarryPartId = nil
                    while !partialCarryIds.isEmpty && chosen == nil {
                        let pid = partialCarryIds.removeFirst()
                        if let pp = partById[pid], pp.wordIds.contains(where: { eligibleSet.contains($0) && !introduced.contains($0) }) { chosen = pp }
                    }
                }
                if chosen == nil {
                    chosen = pickNextBestPart(orderedParts: filteredParts, eligibleSet: eligibleSet, introduced: introduced, topicDomain: topicDomain, lessonDay: lessonDay, slotsLeft: want - picked.count)
                }
                guard let part = chosen else { break }

                let avail = part.wordIds.filter { eligibleSet.contains($0) && !introduced.contains($0) }
                let offset = part.wordIds.count - avail.count
                let take = min(want - picked.count, avail.count)
                let sliceIds = Array(avail.prefix(take))
                for wid in sliceIds { introduced.insert(wid) }
                picked.append(contentsOf: sliceIds)
                slices.append(IOSOxfordSessionPartSlice(partId: part.partId, topicCode: part.topicCode, topicVi: part.topicVi, topicEn: part.topicEn, partNumber: part.partNumber, totalPartsInTopic: part.totalPartsInTopic, situationVi: part.situationVi, sliceWordIds: sliceIds, fullPartWordCount: part.wordIds.count, startOffsetInPart: offset, isContinuation: offset > 0))
                activeCarryPartId = take < avail.count ? part.partId : nil
            }

            introducedFromPool += picked.count
            schedule.append(makeSlot(session: session, lessonDay: lessonDay, isReview: false, isFinal: false, wordIds: picked, slices: slices, cumulative: introducedFromPool))
        }
        return schedule
    }

    private static func pickNextBestPart(orderedParts: [IOSOxfordTopicPart], eligibleSet: Set<String>, introduced: Set<String>, topicDomain: String, lessonDay: Int, slotsLeft: Int) -> IOSOxfordTopicPart? {
        func fitPenalty(_ pt: IOSOxfordTopicPart, _ rem: Int) -> Int { pt.wordIds.count == rem ? 0 : (abs(rem - pt.wordIds.count) == 1 ? 2 : 1) }
        let prefDomains = lessonDomainAffinity.first(where: { topicDomain.localizedCaseInsensitiveContains($0.keyword) })?.domains ?? ["Daily Life", "Family", "Home"]
        let cefrOrder = lessonDay <= 35 ? ["A1", "A2", "B1", "B2"] : (lessonDay <= 75 ? ["A2", "A1", "B1", "B2"] : (lessonDay <= 115 ? ["B1", "B2", "A2", "A1"] : ["B2", "B1", "A2", "A1"]))

        var seenTopics = Set<String>()
        var nextPerTopic: [IOSOxfordTopicPart] = []
        for p in orderedParts where p.wordIds.contains(where: { eligibleSet.contains($0) && !introduced.contains($0) }) {
            if seenTopics.insert(p.topicCode.uppercased()).inserted { nextPerTopic.append(p) }
        }
        guard !nextPerTopic.isEmpty else { return nil }

        func bestStable(_ cands: [IOSOxfordTopicPart]) -> IOSOxfordTopicPart? {
            var best: IOSOxfordTopicPart? = nil, bestSc = Int.max
            for c in cands { let sc = fitPenalty(c, slotsLeft); if sc < bestSc { bestSc = sc; best = c } }
            return best
        }
        for cf in cefrOrder {
            for dom in prefDomains {
                if let hit = bestStable(nextPerTopic.filter { $0.primaryCefr.caseInsensitiveCompare(cf) == .orderedSame && $0.lessonDomainHint.caseInsensitiveCompare(dom) == .orderedSame }) { return hit }
            }
            if let cfHit = bestStable(nextPerTopic.filter { $0.primaryCefr.caseInsensitiveCompare(cf) == .orderedSame }) { return cfHit }
        }
        return bestStable(nextPerTopic)
    }

    private static func projectSlices(wordIds: [String], partById: [String: IOSOxfordTopicPart], wordToPartId: [String: String]) -> [IOSOxfordSessionPartSlice] {
        var orderKeys: [String] = []
        var grouped: [String: [String]] = [:]
        for wid in wordIds {
            let pid = wordToPartId[wid] ?? "GEN_P01"
            if grouped[pid] == nil { orderKeys.append(pid) }
            grouped[pid, default: []].append(wid)
        }
        return orderKeys.map { pid in
            let ids = grouped[pid] ?? []
            if let p = partById[pid] {
                let off = max(0, p.wordIds.firstIndex(of: ids[0]) ?? 0)
                return IOSOxfordSessionPartSlice(partId: p.partId, topicCode: p.topicCode, topicVi: p.topicVi, topicEn: p.topicEn, partNumber: p.partNumber, totalPartsInTopic: p.totalPartsInTopic, situationVi: p.situationVi, sliceWordIds: ids, fullPartWordCount: p.wordIds.count, startOffsetInPart: off, isContinuation: off > 0)
            }
            return IOSOxfordSessionPartSlice(partId: pid, topicCode: "GEN", topicVi: "Từ vựng nền tảng", topicEn: "Core", partNumber: 1, totalPartsInTopic: 1, situationVi: "Giao tiếp", sliceWordIds: ids, fullPartWordCount: ids.count, startOffsetInPart: 0, isContinuation: false)
        }
    }

    private static func makeSlot(session: Int, lessonDay: Int, isReview: Bool, isFinal: Bool, wordIds: [String], slices: [IOSOxfordSessionPartSlice], cumulative: Int) -> IOSOxfordSessionSlot {
        let lid = lessonDay <= 360 ? String(format: "IELTS_D%03d", lessonDay) : String(format: "POST_360_S%03d", session)
        let dom = lessonTopicDomain(forDay: lessonDay)
        let topic = !dom.isEmpty ? dom : (lessonDay <= 360 ? "Bài Ngày \(lessonDay)" : "Từ vựng Oxford độc lập (sau Ngày 360)")
        return IOSOxfordSessionSlot(sessionNumber: session, mappedLessonDay: lessonDay, mappedLessonId: lid, topicVi: topic, isReviewOnly: isReview, isFinalSummary: isFinal, newWordIds: wordIds, partSlices: slices, cumulativeIntroduced: cumulative)
    }
}
