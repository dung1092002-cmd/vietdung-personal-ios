import Foundation

/// 51,177-Word Offline Cambridge Bilingual Dictionary Engine for iPhone & iPad (< 15ms lookup).
final class OfflineDictionaryEngine {
    static let shared = OfflineDictionaryEngine()

    private struct Row {
        let word: String
        let lower: String
        let ipa: String
        let pos: String
        let cefr: String
        let rawSenses: String
    }

    private var rows: [Row] = []
    private var exactIndex: [String: Int] = [:]
    private var loaded = false
    private let lock = NSLock()

    func preloadAsync() {
        DispatchQueue.global(qos: .userInitiated).async { self.ensureLoaded() }
    }

    func ensureLoaded() {
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loaded = true

        guard let url = Bundle.main.url(forResource: "cambridge_bilingual_51k", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }

        rows.reserveCapacity(52000)
        for line in text.components(separatedBy: .newlines) {
            if line.isEmpty || line.hasPrefix("#") { continue }
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false)
            if cols.count < 5 { continue }
            let w = String(cols[0])
            let lw = w.lowercased()
            let idx = rows.count
            rows.append(Row(word: w, lower: lw, ipa: String(cols[1]), pos: String(cols[2]), cefr: String(cols[3]), rawSenses: String(cols[4])))
            if exactIndex[lw] == nil { exactIndex[lw] = idx }
        }
    }

    func search(_ query: String, limit: Int = 20) -> [MobileDictEntry] {
        ensureLoaded()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }

        var out: [MobileDictEntry] = []
        if let idx = exactIndex[q] {
            out.append(buildEntry(rows[idx]))
        }
        for r in rows where out.count < limit {
            if r.lower.hasPrefix(q) && r.lower != q {
                out.append(buildEntry(r))
            }
        }
        return out
    }

    private func buildEntry(_ r: Row) -> MobileDictEntry {
        var senses: [MobileDictSense] = []
        let normalized = r.rawSenses.replacingOccurrences(of: "‖", with: "§")
        for block in normalized.split(separator: "§") {
            let parts = block.split(separator: "¦", omittingEmptySubsequences: false).map(String.init)
            let pos = parts.count > 0 ? parts[0] : r.pos
            let defEn = parts.count > 2 ? parts[2] : ""
            let meaning = parts.count > 3 ? parts[3] : defEn
            var exEn = "", exVi = ""
            if parts.count > 4 {
                let pair = parts[4].components(separatedBy: "::")
                exEn = pair.first ?? ""
                exVi = pair.count > 1 ? pair[1] : ""
            }
            if !meaning.isEmpty || !defEn.isEmpty {
                senses.append(MobileDictSense(pos: pos, defEn: defEn, meaningVi: meaning, exampleEn: exEn, exampleVi: exVi))
            }
        }
        return MobileDictEntry(headword: r.word, ipa: r.ipa, pos: r.pos, cefr: r.cefr, senses: senses)
    }
}
