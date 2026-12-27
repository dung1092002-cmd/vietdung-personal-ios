import Foundation

struct IOSDictionarySense: Identifiable, Hashable {
    var id: Int { senseNumber }
    var senseNumber: Int
    let pos: String
    let posVi: String
    let cefr: String
    let meaningVi: String
    var defEn: String
    var exampleEn: String
    var exampleVi: String
    var collocations: [String]
    var topicPartId: String
    var topicTitleVi: String
}

struct IOSDictionaryEntry: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let term: String
    let ukIpa: String
    let usIpa: String
    let primaryCefr: String
    let posSummary: String
    let shortMeaningVi: String
    let isPhrase: Bool
    let senses: [IOSDictionarySense]
}

struct IOSSavedSenseCard: Codable, Identifiable, Hashable {
    var id: String { cardKey }
    let cardKey: String
    let term: String
    let pos: String
    let posVi: String
    let cefr: String
    let ukIpa: String
    let usIpa: String
    let senseNumber: Int
    let meaningVi: String
    let exampleEn: String
    let exampleVi: String
}

struct IOSDictionaryProfileState: Codable {
    var recentQueries: [String] = []
    var favoriteTerms: [String] = []
    var savedSenseCards: [IOSSavedSenseCard] = []
}

struct IOSDictionarySearchResponse {
    let rawQuery: String
    let primaryHit: IOSDictionaryEntry?
    let matches: [IOSDictionaryEntry]
    let suggestions: [String]
    let matchNoteVi: String
}

enum IOSDictionaryFuzzySupport {
    static let curatedPhrases: [(String, String, String, String, String, String, String, String)] = [
        ("take a shower", "/teɪk ə ˈʃaʊə(r)/", "/teɪk ə ˈʃaʊɚ/", "A1", "tắm vòi hoa sen", "wash yourself while standing under water sprayed from above", "I usually take a shower right after morning exercise.", "Tôi thường tắm vòi hoa sen ngay sau khi tập thể dục buổi sáng."),
        ("make a decision", "/meɪk ə dɪˈsɪʒn/", "/meɪk ə dɪˈsɪʒən/", "A2", "đưa ra quyết định", "decide something after careful thought", "Graduates must make a decision about their career path.", "Sinh viên tốt nghiệp phải đưa ra quyết định về con đường sự nghiệp."),
        ("pay attention to", "/peɪ əˈtenʃn tuː/", "/peɪ əˈtenʃən tuː/", "A2", "chú ý tới, lưu tâm đến", "watch, listen to, or think about someone or something carefully", "Drivers should pay attention to cyclists at busy junctions.", "Tài xế nên chú ý tới người đi xe đạp tại các nút giao đông đúc."),
        ("play an important role", "/pleɪ ən ɪmˈpɔːtnt rəʊl/", "/pleɪ ən ɪmˈpɔːɹtənt ɹoʊl/", "B1", "đóng vai trò quan trọng", "have a significant influence or function in a situation", "Public libraries play an important role in lifelong learning.", "Thư viện công cộng đóng vai trò quan trọng trong việc học tập suốt đời."),
        ("on the other hand", "/ɒn ðɪ ˈʌðə hænd/", "/ɑːn ðɪ ˈʌðɚ hænd/", "B1", "mặt khác (liên từ đối lập)", "used to introduce a contrasting point of view", "Rail travel is clean; on the other hand, rural routes remain limited.", "Đi tàu hỏa rất sạch; mặt khác, các tuyến nông thôn vẫn còn hạn chế."),
        ("take into account", "/teɪk ˈɪntə əˈkaʊnt/", "/teɪk ˈɪntə əˈkaʊnt/", "B2", "cân nhắc, tính đến yếu tố", "consider particular facts when making a plan or judgment", "Urban planners must take into account seasonal flooding risks.", "Các nhà quy hoạch đô thị phải tính đến nguy cơ ngập lụt theo mùa.")
    ]

    static func candidateStems(_ q: String) -> [String] {
        var out: [String] = []
        if q.hasSuffix("ies") && q.count > 4 { out.append(String(q.dropLast(3)) + "y") }
        for suf in ["es", "s", "ed", "d", "ing", "er", "est", "ly"] where q.count > suf.count + 2 && q.hasSuffix(suf) {
            let base = String(q.dropLast(suf.count))
            out.append(base); out.append(base + "e")
            if base.count >= 3, let last = base.last, base.dropLast().last == last { out.append(String(base.dropLast())) }
        }
        if q.hasPrefix("took ") { out.append("take " + q.dropFirst(5)) }
        if q.hasPrefix("made ") { out.append("make " + q.dropFirst(5)) }
        return out
    }

    static func fuzzySuggestions(allEntries: [IOSDictionaryEntry], query: String) -> [String] {
        guard query.count >= 3, let firstChar = query.first else { return ["lifestyle", "habit", "practice", "book"] }
        let qChars = Array(query)
        var cands: [(String, Int)] = []
        for e in allEntries where !e.isPhrase && e.key.first == firstChar && abs(e.key.count - qChars.count) <= 2 {
            let d = editDistance(qChars, Array(e.key))
            if d <= 2 { cands.append((e.term, d * 10 + (e.primaryCefr.isEmpty ? 4 : 0))) }
        }
        return Array(cands.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }.prefix(6).map(\.0))
    }

    private static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        var prev = Array(0...b.count)
        for i in 1...a.count {
            var cur = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                cur[j] = min(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
            }
            prev = cur
        }
        return prev[b.count]
    }
}
