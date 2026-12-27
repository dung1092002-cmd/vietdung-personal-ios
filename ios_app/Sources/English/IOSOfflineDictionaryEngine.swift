import Foundation

/// Full offline English–Vietnamese & Vietnamese–English dictionary engine (words, stems, phrases, homographs, fuzzy suggestions).
final class IOSOfflineDictionaryEngine {
    static let shared = IOSOfflineDictionaryEngine()
    private static let noiseMarkers = ["metric unit of length", "quakers", "christian religions", "fat-soluble vitamin", "purine base", "deoxyribose", "roman catholic church", "roman numeral", "established english expression"]

    private var byKey: [String: IOSDictionaryEntry] = [:]
    private var allEntries: [IOSDictionaryEntry] = []
    private var viIndex: [(entry: IOSDictionaryEntry, viRaw: String, viFold: String, isPrimary: Bool)] = []
    private var loaded = false
    private let lock = NSLock()

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true

        let ox = IOSOxfordCatalog.shared
        ox.ensureLoaded()

        struct Builder {
            var term: String; var uk: String; var us: String; var cefr: String; var senses: [IOSDictionarySense]
        }
        var builders: [String: Builder] = [:]

        func addSense(term: String, uk: String, us: String, pos: String, cefr: String, mvi: String, defEn: String, exEn: String, exVi: String, cols: [String], partId: String, topVi: String) {
            let tClean = term.trimmingCharacters(in: .whitespacesAndNewlines)
            let vClean = mvi.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tClean.isEmpty, !vClean.isEmpty else { return }
            let key = tClean.lowercased()
            let cleanCefr = EnglishStudioIosTokens.cleanCefr(cefr)
            let posVi = EnglishStudioIosTokens.shortPosVi(pos)
            if builders[key] == nil {
                builders[key] = Builder(term: tClean, uk: uk, us: us, cefr: cleanCefr, senses: [])
            } else {
                if builders[key]!.uk.isEmpty && !uk.isEmpty { builders[key]!.uk = uk }
                if builders[key]!.us.isEmpty && !us.isEmpty { builders[key]!.us = us }
                if builders[key]!.cefr.isEmpty && !cleanCefr.isEmpty { builders[key]!.cefr = cleanCefr }
            }
            if let dupIdx = builders[key]!.senses.firstIndex(where: { $0.posVi.caseInsensitiveCompare(posVi) == .orderedSame && $0.meaningVi.caseInsensitiveCompare(vClean) == .orderedSame }) {
                if builders[key]!.senses[dupIdx].defEn.isEmpty && !defEn.isEmpty { builders[key]!.senses[dupIdx].defEn = defEn }
                if builders[key]!.senses[dupIdx].exampleEn.isEmpty && !exEn.isEmpty {
                    builders[key]!.senses[dupIdx].exampleEn = exEn
                    builders[key]!.senses[dupIdx].exampleVi = exVi
                }
                if builders[key]!.senses[dupIdx].collocations.isEmpty && !cols.isEmpty { builders[key]!.senses[dupIdx].collocations = cols }
                if builders[key]!.senses[dupIdx].topicPartId.isEmpty && !partId.isEmpty {
                    builders[key]!.senses[dupIdx].topicPartId = partId
                    builders[key]!.senses[dupIdx].topicTitleVi = topVi
                }
                return
            }
            let num = builders[key]!.senses.count + 1
            builders[key]!.senses.append(IOSDictionarySense(
                senseNumber: num, pos: pos.isEmpty ? "word" : pos, posVi: posVi, cefr: cleanCefr,
                meaningVi: vClean, defEn: defEn, exampleEn: exEn, exampleVi: exVi,
                collocations: cols, topicPartId: partId, topicTitleVi: topVi
            ))
        }

        for w in ox.core3000 + ox.academic5000 {
            addSense(term: w.term, uk: w.ukIpa, us: w.usIpa, pos: w.pos, cefr: w.cefr, mvi: w.meaningVi, defEn: "", exEn: w.exampleEn, exVi: w.exampleVi, cols: [], partId: w.topicPartId, topVi: w.topicTitleVi)
        }

        if let camTxt = IOSGzipReader.readLearningGzipText("cambridge.tsv.gz") {
            for line in camTxt.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
                let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard f.count >= 5 else { continue }
                let term = f[0].trimmingCharacters(in: .whitespaces)
                guard !term.isEmpty else { continue }
                let uk = f[1].trimmingCharacters(in: .whitespaces)
                let us = ox.externalUsIpa[IOSOxfordCatalog.normalizeTerm(term)] ?? ""
                let posSum = f[2].trimmingCharacters(in: .whitespaces)
                let cefr = f[3].trimmingCharacters(in: .whitespaces)
                var added = 0
                for rs in f[4].split(separator: "‖") {
                    let p = rs.split(separator: "¦", omittingEmptySubsequences: false).map(String.init)
                    guard p.count >= 4 else { continue }
                    let sPos = p[0].isEmpty ? posSum : p[0]
                    var defEn = p[2].trimmingCharacters(in: .whitespaces)
                    let mvi = p[3].trimmingCharacters(in: .whitespaces)
                    guard !mvi.isEmpty else { continue }
                    if Self.noiseMarkers.contains(where: { defEn.localizedCaseInsensitiveContains($0) }) { defEn = "" }
                    var exEn = "", exVi = ""
                    var cols: [String] = []
                    if p.count >= 5 && !p[4].isEmpty {
                        for pair in p[4].components(separatedBy: "||") where !pair.isEmpty {
                            let kv = pair.components(separatedBy: "::")
                            if kv.count == 2 && !kv[0].isEmpty {
                                if exEn.isEmpty && kv[0].contains(" ") && kv[0].count > 18 { exEn = kv[0]; exVi = kv[1] }
                                else if cols.count < 3 && kv[0].count < 56 { cols.append("\(kv[0]) (\(kv[1]))") }
                            }
                        }
                    }
                    addSense(term: term, uk: uk, us: us, pos: sPos, cefr: cefr, mvi: mvi, defEn: defEn, exEn: exEn, exVi: exVi, cols: cols, partId: "", topVi: "")
                    added += 1
                    if added >= 4 { break }
                }
            }
        }

        for p in IOSDictionaryFuzzySupport.curatedPhrases {
            addSense(term: p.0, uk: p.1, us: p.2, pos: "phrase", cefr: p.3, mvi: p.4, defEn: p.5, exEn: p.6, exVi: p.7, cols: [], partId: "LIF_P01", topVi: "Sinh hoạt hằng ngày · Phần 1")
        }

        var map: [String: IOSDictionaryEntry] = [:]
        var vIdx: [(IOSDictionaryEntry, String, String, Bool)] = []
        for (k, b) in builders where !b.senses.isEmpty {
            let posList = Array(NSOrderedSet(array: b.senses.map(\.posVi))) as? [String] ?? [b.senses[0].posVi]
            let entry = IOSDictionaryEntry(
                key: k, term: b.term, ukIpa: b.uk, usIpa: b.us, primaryCefr: b.cefr,
                posSummary: posList.joined(separator: ", "), shortMeaningVi: b.senses[0].meaningVi,
                isPhrase: b.term.contains(" "), senses: b.senses
            )
            map[k] = entry
            for s in b.senses {
                vIdx.append((entry, s.meaningVi.lowercased(), IOSOxfordCatalog.foldVi(s.meaningVi), s.senseNumber == 1))
            }
        }
        self.byKey = map
        self.allEntries = map.values.sorted { $0.term.localizedCaseInsensitiveCompare($1.term) == .orderedAscending }
        self.viIndex = vIdx
    }

    func getExact(_ term: String) -> IOSDictionaryEntry? {
        ensureLoaded()
        return byKey[term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
    }

    func search(_ rawQuery: String, limit: Int = 36) -> IOSDictionarySearchResponse {
        ensureLoaded()
        let raw = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let qLow = IOSOxfordCatalog.normalizeTerm(raw)
        if qLow.isEmpty {
            let starter = Array(allEntries.filter { ($0.primaryCefr == "A1" || $0.primaryCefr == "A2") && !$0.isPhrase }.prefix(18))
            return IOSDictionarySearchResponse(rawQuery: "", primaryHit: starter.first, matches: starter, suggestions: [], matchNoteVi: "Nhập từ tiếng Anh, cụm từ hoặc nghĩa tiếng Việt để tra cứu.")
        }

        var scored: [String: (entry: IOSDictionaryEntry, score: Int, reason: String)] = [:]
        func put(_ e: IOSDictionaryEntry, _ sc: Int, _ rsn: String) {
            if let cur = scored[e.key], cur.score >= sc { return }
            scored[e.key] = (e, sc, rsn)
        }

        if let exact = byKey[qLow] { put(exact, 1000, "Khớp chính xác mục từ") }
        for stem in IOSDictionaryFuzzySupport.candidateStems(qLow) {
            if let hit = byKey[stem] { put(hit, 920, "Dạng gốc của \"\(raw)\": \(hit.term)") }
        }
        for e in allEntries {
            if e.key.hasPrefix(qLow) && e.key != qLow {
                put(e, max(700, 820 - (e.key.count - qLow.count) * 8), "Khớp đầu từ tiếng Anh")
            } else if qLow.count >= 3 && e.isPhrase && e.key.contains(qLow) {
                put(e, 690, "Cụm từ liên quan")
            }
        }

        let qFold = IOSOxfordCatalog.foldVi(raw)
        let rawViLow = raw.lowercased()
        if qFold.count >= 2 {
            for item in viIndex {
                let rawParts = item.viRaw.split(whereSeparator: { $0 == ";" || $0 == "," }).map { $0.trimmingCharacters(in: .whitespaces) }
                let foldGlosses = rawParts.map { IOSOxfordCatalog.foldVi($0) }
                let leadBonus = (item.isPrimary && foldGlosses.first == qFold ? 50 : 0) + ((item.entry.primaryCefr == "A1" || item.entry.primaryCefr == "A2") ? 15 : 0)
                if rawParts.contains(rawViLow) {
                    put(item.entry, 950 + leadBonus, "Khớp nghĩa tiếng Việt \"\(raw)\"")
                } else if item.viFold == qFold || foldGlosses.contains(qFold) {
                    put(item.entry, 910 + leadBonus, "Khớp nghĩa Việt không dấu \"\(raw)\"")
                } else if qFold.contains(" ") && (" " + item.viFold + " ").contains(" " + qFold + " ") {
                    put(item.entry, 785, "Chứa cụm nghĩa Việt \"\(raw)\"")
                }
            }
        }

        let hits = scored.values.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.entry.term.count != $1.entry.term.count { return $0.entry.term.count < $1.entry.term.count }
            return $0.entry.term < $1.entry.term
        }.prefix(limit)

        if let top = hits.first {
            return IOSDictionarySearchResponse(rawQuery: raw, primaryHit: top.entry, matches: hits.map(\.entry), suggestions: [], matchNoteVi: top.reason)
        }
        let suggs = IOSDictionaryFuzzySupport.fuzzySuggestions(allEntries: allEntries, query: qLow)
        return IOSDictionarySearchResponse(rawQuery: raw, primaryHit: nil, matches: [], suggestions: suggs, matchNoteVi: "Không tìm thấy \"\(raw)\" trong kho từ điển ngoại tuyến.")
    }
}
