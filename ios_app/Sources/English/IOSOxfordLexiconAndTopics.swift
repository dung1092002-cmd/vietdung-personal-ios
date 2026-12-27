import Foundation

struct IOSOxfordWordEntry: Identifiable, Hashable {
    let id: String
    let pool: String
    let idx: Int
    let term: String
    let sense: String
    let pos: String
    let cefr: String
    let ukIpa: String
    let usIpa: String
    let meaningVi: String
    let exampleEn: String
    let exampleVi: String
    let topicPartId: String
    let topicTitleVi: String
    let situationVi: String
}

struct IOSOxfordTopicPart: Identifiable, Hashable {
    var id: String { partId }
    let partId: String
    let topicCode: String
    let topicVi: String
    let topicEn: String
    let partNumber: Int
    let totalPartsInTopic: Int
    let situationVi: String
    let primaryCefr: String
    let wordIds: [String]

    var displayTitle: String {
        totalPartsInTopic <= 1 ? topicVi : "\(topicVi) · Phần \(partNumber)/\(totalPartsInTopic)"
    }
}

struct IOSOxfordTopicGroup: Identifiable, Hashable {
    var id: String { topicCode }
    let topicCode: String
    let topicVi: String
    let topicEn: String
    let parts: [IOSOxfordTopicPart]
    let totalWords: Int
}

struct IOSOxfordSrsCard: Codable, Hashable {
    var wordId: String
    var stage: Int // 0..5 -> +1,+3,+7,+14,+30,+60 days
    var dueDayOffset: Int
    var correctStreak: Int
    var lapses: Int
}

struct IOSOxfordSrsState: Codable {
    var planCode: String = "A" // A=30/day+review, B=90-day(40/day), C=2340 milestone
    var halfLoadMode: Bool = false
    var cards: [String: IOSOxfordSrsCard] = [:]
    var completedParts: Set<String> = []
}

/// Offline Oxford 3000 Core + 5000 Academic + US IPA + 34 Semantic Topics & 329 Parts Catalog on iOS/iPadOS.
final class IOSOxfordCatalog {
    static let shared = IOSOxfordCatalog()

    private(set) var core3000: [IOSOxfordWordEntry] = []
    private(set) var academic5000: [IOSOxfordWordEntry] = []
    private(set) var byId: [String: IOSOxfordWordEntry] = [:]
    private(set) var byLowerTerm: [String: [IOSOxfordWordEntry]] = [:]
    private(set) var externalUsIpa: [String: String] = [:]
    private(set) var topics: [IOSOxfordTopicGroup] = []
    private(set) var parts: [IOSOxfordTopicPart] = []
    private(set) var partById: [String: IOSOxfordTopicPart] = [:]
    private var loaded = false
    private let lock = NSLock()

    static func foldVi(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        let replaced = raw.lowercased()
            .replacingOccurrences(of: "đ", with: "d")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
        let allowed = replaced.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : Character(" ") }
        return String(allowed).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func normalizeTerm(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;:!?\"'“”()[]")))
            .lowercased()
    }

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true

        var usById: [String: String] = [:]
        var usByTerm: [String: String] = [:]
        if let usTxt = IOSGzipReader.readLearningGzipText("oxford_us_ipa.tsv.gz") {
            for line in usTxt.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
                let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard c.count >= 7 else { continue }
                let id = c[0].trimmingCharacters(in: .whitespaces)
                let term = Self.normalizeTerm(c[3])
                let ipa = c[6].trimmingCharacters(in: .whitespaces)
                guard !ipa.isEmpty else { continue }
                if id.uppercased() != "CAMB" { usById[id] = ipa }
                if !term.isEmpty && usByTerm[term] == nil { usByTerm[term] = ipa }
            }
        }
        self.externalUsIpa = usByTerm

        struct RawTopicRow {
            let code: String; let vi: String; let en: String; let sitVi: String
            let partId: String; let pNum: Int; let pTot: Int; let ord: Int
        }
        var topicMeta: [String: RawTopicRow] = [:]
        var topicOrder: [String] = []
        if let topTxt = IOSGzipReader.readLearningGzipText("oxford_core_topics.tsv.gz") {
            for line in topTxt.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
                let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard c.count >= 11 else { continue }
                let wid = c[0].trimmingCharacters(in: .whitespaces)
                let tCode = c[1].trimmingCharacters(in: .whitespaces)
                if !topicOrder.contains(tCode) { topicOrder.append(tCode) }
                topicMeta[wid] = RawTopicRow(
                    code: tCode, vi: c[2], en: c[3], sitVi: c[5],
                    partId: c[7].trimmingCharacters(in: .whitespaces),
                    pNum: max(1, Int(c[8].trimmingCharacters(in: .whitespaces)) ?? 1),
                    pTot: max(1, Int(c[9].trimmingCharacters(in: .whitespaces)) ?? 1),
                    ord: max(1, Int(c[10].trimmingCharacters(in: .whitespaces)) ?? 1)
                )
            }
        }

        var coreArr: [IOSOxfordWordEntry] = []
        var acadArr: [IOSOxfordWordEntry] = []
        var idMap: [String: IOSOxfordWordEntry] = [:]
        var termMap: [String: [IOSOxfordWordEntry]] = [:]

        if let lexRoot = IOSGzipReader.learningURL("lexicon"),
           let files = try? FileManager.default.contentsOfDirectory(at: lexRoot, includingPropertiesForKeys: nil) {
            for url in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where url.pathExtension.lowercased() == "tsv" {
                let fname = url.lastPathComponent.lowercased()
                let isCore = fname.hasPrefix("core_")
                let isAcad = fname.hasPrefix("acad_")
                guard isCore || isAcad, let txt = try? String(contentsOf: url, encoding: .utf8) else { continue }
                let pool = isCore ? "OX3K" : "OX5K"
                for line in txt.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
                    let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                    guard c.count >= 8, let idx = Int(c[0].trimmingCharacters(in: .whitespaces)) else { continue }
                    let wid = "\(pool)_\(String(format: "%04d", idx))"
                    guard idMap[wid] == nil else { continue }
                    let term = c[1].trimmingCharacters(in: .whitespaces)
                    let norm = Self.normalizeTerm(term)
                    let us = usById[wid] ?? usByTerm[norm] ?? ""
                    let tm = topicMeta[wid]
                    let topTitle = tm.map { $0.pTot <= 1 ? $0.vi : "\($0.vi) · Phần \($0.pNum)/\($0.pTot)" } ?? ""
                    let entry = IOSOxfordWordEntry(
                        id: wid, pool: pool, idx: idx, term: term, sense: c[2].trimmingCharacters(in: .whitespaces),
                        pos: c[4].trimmingCharacters(in: .whitespaces), cefr: EnglishStudioIosTokens.cleanCefr(c[5]),
                        ukIpa: c[3].trimmingCharacters(in: .whitespaces), usIpa: us,
                        meaningVi: c[7].trimmingCharacters(in: .whitespaces),
                        exampleEn: c.count > 8 ? c[8].trimmingCharacters(in: .whitespaces) : "",
                        exampleVi: c.count > 9 ? c[9].trimmingCharacters(in: .whitespaces) : "",
                        topicPartId: tm?.partId ?? "", topicTitleVi: topTitle, situationVi: tm?.sitVi ?? ""
                    )
                    idMap[wid] = entry
                    if isCore { coreArr.append(entry) } else { acadArr.append(entry) }
                    if !norm.isEmpty { termMap[norm, default: []].append(entry) }
                }
            }
        }

        self.core3000 = coreArr.sorted { $0.idx < $1.idx }
        self.academic5000 = acadArr.sorted { $0.idx < $1.idx }
        self.byId = idMap
        self.byLowerTerm = termMap

        var groupedByPart: [String: [(Int, String, RawTopicRow)]] = [:]
        for (wid, tm) in topicMeta where idMap[wid] != nil {
            groupedByPart[tm.partId, default: []].append((tm.ord, wid, tm))
        }
        var builtParts: [IOSOxfordTopicPart] = []
        for (pid, rows) in groupedByPart {
            let sorted = rows.sorted { $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 < $1.0 }
            let f = sorted[0].2
            let wids = sorted.map(\.1)
            let cefr = wids.compactMap { idMap[$0]?.cefr }.filter { !$0.isEmpty }.sorted().first ?? "A1"
            builtParts.append(IOSOxfordTopicPart(
                partId: pid, topicCode: f.code, topicVi: f.vi, topicEn: f.en,
                partNumber: f.pNum, totalPartsInTopic: f.pTot, situationVi: f.sitVi,
                primaryCefr: cefr, wordIds: wids
            ))
        }
        builtParts.sort {
            let aIdx = topicOrder.firstIndex(of: $0.topicCode) ?? 999
            let bIdx = topicOrder.firstIndex(of: $1.topicCode) ?? 999
            return aIdx == bIdx ? $0.partNumber < $1.partNumber : aIdx < bIdx
        }
        self.parts = builtParts
        self.partById = Dictionary(uniqueKeysWithValues: builtParts.map { ($0.partId, $0) })

        var groups: [IOSOxfordTopicGroup] = []
        for code in topicOrder {
            let sub = builtParts.filter { $0.topicCode == code }
            guard let first = sub.first else { continue }
            groups.append(IOSOxfordTopicGroup(
                topicCode: code, topicVi: first.topicVi, topicEn: first.topicEn,
                parts: sub, totalWords: sub.reduce(0) { $0 + $1.wordIds.count }
            ))
        }
        self.topics = groups
    }

    func wordsForDay(_ day: Int, planCode: String, halfLoad: Bool) -> [IOSOxfordWordEntry] {
        ensureLoaded()
        guard !core3000.isEmpty else { return [] }
        let basePerDay = planCode == "B" ? 40 : (planCode == "C" ? 26 : 30)
        let count = halfLoad ? max(10, basePerDay / 2) : basePerDay
        let start = ((max(1, day) - 1) * count) % core3000.count
        var slice: [IOSOxfordWordEntry] = []
        for i in 0..<min(count, core3000.count) {
            slice.append(core3000[(start + i) % core3000.count])
        }
        return slice
    }

    func searchParts(_ query: String, cefr: String = "") -> [IOSOxfordTopicPart] {
        ensureLoaded()
        let qFold = Self.foldVi(query)
        let cf = cefr.uppercased()
        return parts.filter { part in
            if !cf.isEmpty && cf != "ALL" {
                let hasCefr = part.wordIds.contains { byId[$0]?.cefr == cf }
                if !hasCefr { return false }
            }
            guard !qFold.isEmpty else { return true }
            if Self.foldVi(part.displayTitle).contains(qFold) || Self.foldVi(part.situationVi).contains(qFold) || Self.foldVi(part.topicEn).contains(qFold) {
                return true
            }
            return part.wordIds.contains { wid in
                guard let w = byId[wid] else { return false }
                return w.term.lowercased().contains(qFold) || Self.foldVi(w.meaningVi).contains(qFold)
            }
        }
    }
}
