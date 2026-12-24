import Foundation

struct IOSCustomScoreMeta: Codable, Identifiable, Hashable {
    let id: String; let title: String; let composer: String; let keyAndMeter: String
    let overview: String; let xmlFileName: String?; let pageFiles: [String]; let addedAtUtc: String
}

private struct FlexiblePackScoreDTO: Codable {
    let id: String?; let title: String?; let composer: String?
    let keyAndMeter: String?; let overview: String?; let musicXmlContent: String?
    enum CodingKeys: String, CodingKey {
        case id, Id, title, Title, composer, Composer, keyAndMeter, KeyAndMeter, overview, Overview, musicXmlContent, MusicXmlContent
    }
    init(id: String?, title: String?, composer: String?, keyAndMeter: String?, overview: String?, musicXmlContent: String?) {
        self.id = id; self.title = title; self.composer = composer; self.keyAndMeter = keyAndMeter; self.overview = overview; self.musicXmlContent = musicXmlContent
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? c.decodeIfPresent(String.self, forKey: .Id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? c.decodeIfPresent(String.self, forKey: .Title)
        composer = try c.decodeIfPresent(String.self, forKey: .composer) ?? c.decodeIfPresent(String.self, forKey: .Composer)
        keyAndMeter = try c.decodeIfPresent(String.self, forKey: .keyAndMeter) ?? c.decodeIfPresent(String.self, forKey: .KeyAndMeter)
        overview = try c.decodeIfPresent(String.self, forKey: .overview) ?? c.decodeIfPresent(String.self, forKey: .Overview)
        musicXmlContent = try c.decodeIfPresent(String.self, forKey: .musicXmlContent) ?? c.decodeIfPresent(String.self, forKey: .MusicXmlContent)
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(id, forKey: .id); try c.encodeIfPresent(title, forKey: .title); try c.encodeIfPresent(composer, forKey: .composer)
        try c.encodeIfPresent(keyAndMeter, forKey: .keyAndMeter); try c.encodeIfPresent(overview, forKey: .overview); try c.encodeIfPresent(musicXmlContent, forKey: .musicXmlContent)
    }
}

private struct FlexiblePackLessonDTO: Decodable {
    let id: String?; let dayNumber: Int?; let phaseIndex: Int?; let title: String?; let goal: String?
    let theory: String?; let listeningTitle: String?; let listeningTranscript: String?; let practicePrompt: String?; let rubric: String?
    enum CodingKeys: String, CodingKey {
        case id, Id, day, dayNumber, DayNumber, phaseIndex, PhaseIndex, title, Title, goal, dailyGoal, DailyGoal
        case theory, theoryContent, TheoryContent, listeningTitle, ListeningTitle, listeningTranscript, ListeningTranscript, practicePrompt, PracticePrompt, rubric, offlineRubric, OfflineRubric
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? c.decodeIfPresent(String.self, forKey: .Id)
        dayNumber = try c.decodeIfPresent(Int.self, forKey: .day) ?? c.decodeIfPresent(Int.self, forKey: .dayNumber) ?? c.decodeIfPresent(Int.self, forKey: .DayNumber)
        phaseIndex = try c.decodeIfPresent(Int.self, forKey: .phaseIndex) ?? c.decodeIfPresent(Int.self, forKey: .PhaseIndex)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? c.decodeIfPresent(String.self, forKey: .Title)
        goal = try c.decodeIfPresent(String.self, forKey: .goal) ?? c.decodeIfPresent(String.self, forKey: .dailyGoal) ?? c.decodeIfPresent(String.self, forKey: .DailyGoal)
        theory = try c.decodeIfPresent(String.self, forKey: .theory) ?? c.decodeIfPresent(String.self, forKey: .theoryContent) ?? c.decodeIfPresent(String.self, forKey: .TheoryContent)
        listeningTitle = try c.decodeIfPresent(String.self, forKey: .listeningTitle) ?? c.decodeIfPresent(String.self, forKey: .ListeningTitle)
        listeningTranscript = try c.decodeIfPresent(String.self, forKey: .listeningTranscript) ?? c.decodeIfPresent(String.self, forKey: .ListeningTranscript)
        practicePrompt = try c.decodeIfPresent(String.self, forKey: .practicePrompt) ?? c.decodeIfPresent(String.self, forKey: .PracticePrompt)
        rubric = try c.decodeIfPresent(String.self, forKey: .rubric) ?? c.decodeIfPresent(String.self, forKey: .offlineRubric) ?? c.decodeIfPresent(String.self, forKey: .OfflineRubric)
    }
}

private struct FlexibleContentPackDTO: Decodable {
    let englishLessons: [FlexiblePackLessonDTO]?; let pianoLessons: [FlexiblePackLessonDTO]?; let scores: [FlexiblePackScoreDTO]?
    enum CodingKeys: String, CodingKey { case englishLessons, EnglishLessons, pianoLessons, PianoLessons, scores, Scores }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        englishLessons = try c.decodeIfPresent([FlexiblePackLessonDTO].self, forKey: .englishLessons) ?? c.decodeIfPresent([FlexiblePackLessonDTO].self, forKey: .EnglishLessons)
        pianoLessons = try c.decodeIfPresent([FlexiblePackLessonDTO].self, forKey: .pianoLessons) ?? c.decodeIfPresent([FlexiblePackLessonDTO].self, forKey: .PianoLessons)
        scores = try c.decodeIfPresent([FlexiblePackScoreDTO].self, forKey: .scores) ?? c.decodeIfPresent([FlexiblePackScoreDTO].self, forKey: .Scores)
    }
}

private struct ExportedContentPackDTO: Encodable {
    let schemaVersion: Int; let packName: String; let exportedAtUtc: String
    let englishLessons: [SeedEnglishLesson]; let pianoLessons: [SeedPianoLesson]; let scores: [FlexiblePackScoreDTO]
}

enum IOSUserContentStore {
    static var rootDir: URL {
        (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory).appendingPathComponent("VietDung2/UserContent", isDirectory: true)
    }
    static var scoresDir: URL { rootDir.appendingPathComponent("Scores", isDirectory: true) }
    private static var scoresMetaURL: URL { rootDir.appendingPathComponent("custom-scores.json") }
    private static var englishURL: URL { rootDir.appendingPathComponent("custom-english.json") }
    private static var pianoURL: URL { rootDir.appendingPathComponent("custom-piano-lessons.json") }

    static func loadCustomScoreMetas() -> [IOSCustomScoreMeta] { loadList(scoresMetaURL) }
    static func loadCustomEnglishLessons() -> [SeedEnglishLesson] { loadList(englishURL) }
    static func loadCustomPianoLessons() -> [SeedPianoLesson] { loadList(pianoURL) }

    static func loadCustomScoreEntries() -> [IOSPianoLibraryEntry] {
        var out: [IOSPianoLibraryEntry] = []
        for meta in loadCustomScoreMetas() {
            let pages = meta.pageFiles.map { scoresDir.appendingPathComponent($0).path }.filter { FileManager.default.fileExists(atPath: $0) }
            var compiled: CompiledPianoScore?
            if let xf = meta.xmlFileName, let data = try? Data(contentsOf: scoresDir.appendingPathComponent(xf)) {
                compiled = MusicXmlScoreParser.loadFromData(data, id: meta.id, title: meta.title, composer: meta.composer, keyAndMeter: meta.keyAndMeter, pagePaths: pages)
            }
            if compiled == nil && !pages.isEmpty {
                compiled = CompiledPianoScore(id: meta.id, title: meta.title, composer: meta.composer, keyAndMeter: meta.keyAndMeter, baseBpm: 70, totalMeasures: 1, isFullMusicXml: true, events: [], pedals: [], measures: [], engravedPageNames: pages, sections: [])
            }
            guard let sc = compiled else { continue }
            let shortName = meta.title.count > 26 ? String(meta.title.prefix(24)) + "…" : meta.title
            out.append(IOSPianoLibraryEntry(id: meta.id, shortNavName: "★ \(shortName)", vietnameseTitle: meta.title, composer: meta.composer, keyAndMeter: meta.keyAndMeter, overview: meta.overview, pagePrefix: meta.id, rawPageCount: max(1, pages.count), hasFullMusicXml: true, fullScore: sc, legacyScore: PianoSheetLibrary.allScores[0]))
        }
        return out
    }

    @discardableResult
    static func addMusicXmlFile(from url: URL, customTitle: String? = nil, customComposer: String? = nil) throws -> String {
        let data = try Data(contentsOf: url)
        let title = (customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
        let composer = (customComposer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Bản nhạc thêm bởi bạn"
        return try saveMusicXmlData(data, title: title, composer: composer)
    }

    @discardableResult
    private static func saveMusicXmlData(_ data: Data, title: String, composer: String) throws -> String {
        let id = "CUSTOM_" + String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10))
        guard let parsed = MusicXmlScoreParser.loadFromData(data, id: id, title: title, composer: composer, keyAndMeter: "MusicXML") else {
            throw NSError(domain: "VietDung2", code: 422, userInfo: [NSLocalizedDescriptionKey: "Tệp MusicXML không hợp lệ hoặc không có ô nhịp."])
        }
        try FileManager.default.createDirectory(at: scoresDir, withIntermediateDirectories: true)
        let xmlName = "\(id).musicxml"
        try data.write(to: scoresDir.appendingPathComponent(xmlName), options: .atomic)
        var metas = loadCustomScoreMetas()
        metas.append(IOSCustomScoreMeta(id: id, title: title, composer: composer, keyAndMeter: "\(Int(parsed.baseBpm.rounded())) BPM • \(parsed.totalMeasures) ô nhịp (MusicXML)", overview: "Nạp từ mục Cập nhật dữ liệu.", xmlFileName: xmlName, pageFiles: [], addedAtUtc: ISO8601DateFormatter().string(from: Date())))
        try saveList(metas, to: scoresMetaURL)
        return title
    }

    @discardableResult
    static func addSheetImages(title: String, urls: [URL]) throws -> String {
        guard !urls.isEmpty else { throw NSError(domain: "VietDung2", code: 422, userInfo: [NSLocalizedDescriptionKey: "Chưa chọn ảnh sheet nhạc."]) }
        try FileManager.default.createDirectory(at: scoresDir, withIntermediateDirectories: true)
        let id = "SHEET_" + String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10))
        var saved: [String] = []
        for (i, u) in urls.enumerated() {
            let ext = u.pathExtension.lowercased()
            guard ["png", "jpg", "jpeg", "heic"].contains(ext), let imgData = try? Data(contentsOf: u) else { continue }
            let name = String(format: "%@_p%02d.%@", id, i + 1, ext)
            try imgData.write(to: scoresDir.appendingPathComponent(name), options: .atomic); saved.append(name)
        }
        guard !saved.isEmpty else { throw NSError(domain: "VietDung2", code: 422, userInfo: [NSLocalizedDescriptionKey: "Không đọc được tệp ảnh hợp lệ."]) }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Sheet ảnh mới" : title.trimmingCharacters(in: .whitespacesAndNewlines)
        var metas = loadCustomScoreMetas()
        metas.append(IOSCustomScoreMeta(id: id, title: cleanTitle, composer: "Bản phổ ảnh", keyAndMeter: "\(saved.count) trang ảnh", overview: "Bản phổ ảnh nạp từ mục Cập nhật dữ liệu.", xmlFileName: nil, pageFiles: saved, addedAtUtc: ISO8601DateFormatter().string(from: Date())))
        try saveList(metas, to: scoresMetaURL)
        return cleanTitle
    }

    @discardableResult
    static func addQuickLesson(isPiano: Bool, title: String, goal: String, theory: String, currentMaxDay: Int) throws -> Int {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines); let g = goal.trimmingCharacters(in: .whitespacesAndNewlines); let body = theory.trimmingCharacters(in: .whitespacesAndNewlines)
        if isPiano {
            var list = loadCustomPianoLessons()
            let nextDay = max(60, max(currentMaxDay, list.map(\.day).max() ?? 60)) + 1
            list.append(SeedPianoLesson(id: "PIANO_CUSTOM_" + String(UUID().uuidString.prefix(8)), day: nextDay, phaseIndex: 4, phaseTitle: "Mở rộng cá nhân", title: t, goal: g, source: "Người dùng", standardTag: "Custom", formulaSheet: g, theory: body, practicePrompt: g, modelAnswer: "", rubric: "Tự luyện & ghi chú tiến độ.", vocabs: [], quizzes: []))
            try saveList(list, to: pianoURL); return nextDay
        }
        var list = loadCustomEnglishLessons()
        let nextDay = max(360, max(currentMaxDay, list.map(\.day).max() ?? 360)) + 1
        list.append(SeedEnglishLesson(id: "ENG_CUSTOM_" + String(UUID().uuidString.prefix(8)), day: nextDay, phaseIndex: 12, phaseTitle: "Mở rộng cá nhân", title: t, goal: g, standardTag: "Custom", theory: body, readingTitle: t, readingBody: body, listeningTitle: t, listeningTranscript: body, practicePrompt: g, modelAnswer: "", quizzes: []))
        try saveList(list, to: englishURL); return nextDay
    }

    static func importContentPack(from url: URL, maxEngDay: Int, maxPianoDay: Int) throws -> (scores: Int, english: Int, piano: Int) {
        let data = try Data(contentsOf: url); let dec = JSONDecoder()
        var sCount = 0; var eCount = 0; var pCount = 0
        if let pack = try? dec.decode(FlexibleContentPackDTO.self, from: data), (pack.englishLessons != nil || pack.pianoLessons != nil || pack.scores != nil) {
            for e in pack.englishLessons ?? [] { upsertEnglish(e, fallbackDay: max(360, maxEngDay) + eCount + 1); eCount += 1 }
            for p in pack.pianoLessons ?? [] { upsertPiano(p, fallbackDay: max(60, maxPianoDay) + pCount + 1); pCount += 1 }
            for s in pack.scores ?? [] {
                guard let xml = s.musicXmlContent, !xml.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let xData = xml.data(using: .utf8) else { continue }
                if (try? saveMusicXmlData(xData, title: s.title ?? "Bản nhạc mới", composer: s.composer ?? "Nhạc sĩ")) != nil { sCount += 1 }
            }
            return (sCount, eCount, pCount)
        }
        if let arr = try? dec.decode([FlexiblePackLessonDTO].self, from: data) {
            for l in arr {
                if (l.id ?? "").uppercased().hasPrefix("PIANO") { upsertPiano(l, fallbackDay: max(60, maxPianoDay) + pCount + 1); pCount += 1 }
                else { upsertEnglish(l, fallbackDay: max(360, maxEngDay) + eCount + 1); eCount += 1 }
            }
            return (sCount, eCount, pCount)
        }
        if let one = try? dec.decode(FlexiblePackLessonDTO.self, from: data), one.title != nil {
            if (one.id ?? "").uppercased().hasPrefix("PIANO") { upsertPiano(one, fallbackDay: max(60, maxPianoDay) + 1); pCount = 1 }
            else { upsertEnglish(one, fallbackDay: max(360, maxEngDay) + 1); eCount = 1 }
        }
        return (sCount, eCount, pCount)
    }

    static func exportContentPackData() -> Data? {
        let scoreDtos = loadCustomScoreMetas().map { m in
            FlexiblePackScoreDTO(id: m.id, title: m.title, composer: m.composer, keyAndMeter: m.keyAndMeter, overview: m.overview, musicXmlContent: m.xmlFileName.flatMap { try? String(contentsOf: scoresDir.appendingPathComponent($0), encoding: .utf8) })
        }
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(ExportedContentPackDTO(schemaVersion: 1, packName: "VietDung Custom Content Pack", exportedAtUtc: ISO8601DateFormatter().string(from: Date()), englishLessons: loadCustomEnglishLessons(), pianoLessons: loadCustomPianoLessons(), scores: scoreDtos))
    }

    static func removeItem(kind: String, id: String) {
        if kind == "score" {
            var metas = loadCustomScoreMetas()
            if let idx = metas.firstIndex(where: { $0.id == id }) {
                let removed = metas.remove(at: idx); try? saveList(metas, to: scoresMetaURL)
                if let xf = removed.xmlFileName { try? FileManager.default.removeItem(at: scoresDir.appendingPathComponent(xf)) }
                for pf in removed.pageFiles { try? FileManager.default.removeItem(at: scoresDir.appendingPathComponent(pf)) }
            }
        } else if kind == "piano" {
            var list = loadCustomPianoLessons(); list.removeAll { $0.id == id }; try? saveList(list, to: pianoURL)
        } else {
            var list = loadCustomEnglishLessons(); list.removeAll { $0.id == id }; try? saveList(list, to: englishURL)
        }
    }

    private static func upsertEnglish(_ dto: FlexiblePackLessonDTO, fallbackDay: Int) {
        var list = loadCustomEnglishLessons()
        let id = (dto.id?.isEmpty == false ? dto.id! : "ENG_CUSTOM_" + String(UUID().uuidString.prefix(8)))
        let body = dto.theory ?? ""
        let item = SeedEnglishLesson(id: id, day: dto.dayNumber ?? fallbackDay, phaseIndex: dto.phaseIndex ?? 12, phaseTitle: "Mở rộng cá nhân", title: dto.title ?? "Bài Tiếng Anh \(fallbackDay)", goal: dto.goal ?? "", standardTag: "Custom", theory: body, readingTitle: dto.title ?? "", readingBody: body, listeningTitle: dto.listeningTitle ?? "", listeningTranscript: dto.listeningTranscript ?? "", practicePrompt: dto.practicePrompt ?? "", modelAnswer: "", quizzes: [])
        if let i = list.firstIndex(where: { $0.id == id }) { list[i] = item } else { list.append(item) }
        try? saveList(list, to: englishURL)
    }

    private static func upsertPiano(_ dto: FlexiblePackLessonDTO, fallbackDay: Int) {
        var list = loadCustomPianoLessons()
        let id = (dto.id?.isEmpty == false ? dto.id! : "PIANO_CUSTOM_" + String(UUID().uuidString.prefix(8)))
        let item = SeedPianoLesson(id: id, day: dto.dayNumber ?? fallbackDay, phaseIndex: dto.phaseIndex ?? 4, phaseTitle: "Mở rộng cá nhân", title: dto.title ?? "Bài Piano \(fallbackDay)", goal: dto.goal ?? "", source: "Gói cập nhật", standardTag: "Custom", formulaSheet: dto.goal ?? "", theory: dto.theory ?? "", practicePrompt: dto.practicePrompt ?? "", modelAnswer: "", rubric: dto.rubric ?? "Tự luyện.", vocabs: [], quizzes: [])
        if let i = list.firstIndex(where: { $0.id == id }) { list[i] = item } else { list.append(item) }
        try? saveList(list, to: pianoURL)
    }

    private static func loadList<T: Decodable>(_ url: URL) -> [T] {
        guard let d = try? Data(contentsOf: url), let items = try? JSONDecoder().decode([T].self, from: d) else { return [] }
        return items
    }
    private static func saveList<T: Encodable>(_ items: [T], to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted]
        try enc.encode(items).write(to: url, options: .atomic)
    }
}
