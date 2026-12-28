import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct IOSPianoLibraryEntry: Identifiable, Hashable {
    let id: String
    let shortNavName: String
    let vietnameseTitle: String
    let composer: String
    let keyAndMeter: String
    let overview: String
    let pagePrefix: String
    let rawPageCount: Int
    let hasFullMusicXml: Bool
    let fullScore: CompiledPianoScore
    var urtextScore: CompiledPianoScore? = nil
    let legacyScore: PianoSheetScore
    var originalTitle: String = ""
    var traditionalTitle: String = ""
    var pinyin: String = ""
    var performer: String = ""
    var keyLabel: String = ""
    var meterLabel: String = ""
    var bpm: Int = 70
    var measureCount: Int = 0
    var coverFileName: String = ""
    var addedOrder: Int = 0

    var effectiveMeasures: Int { measureCount > 0 ? measureCount : fullScore.totalMeasures }
    func score(urtext: Bool) -> CompiledPianoScore { (urtext ? urtextScore : nil) ?? fullScore }
    var displayOriginalTitle: String {
        if !originalTitle.isEmpty { return originalTitle }
        if let o = vietnameseTitle.lastIndex(of: "("), let c = vietnameseTitle.lastIndex(of: ")"), o < c {
            return String(vietnameseTitle[vietnameseTitle.index(after: o)..<c]).trimmingCharacters(in: .whitespaces)
        }
        return ""
    }
    var displayVietnameseTitle: String {
        if !originalTitle.isEmpty { return vietnameseTitle }
        if let o = vietnameseTitle.lastIndex(of: "(") { return String(vietnameseTitle[..<o]).trimmingCharacters(in: .whitespaces) }
        return vietnameseTitle
    }
}

enum IOSPianoScoreRegistry {
    private static let builtInEntries: [IOSPianoLibraryEntry] = buildAll() + loadCatalogEntries(startOrder: 6)
    #if canImport(UIKit)
    private static let imageCache = NSCache<NSString, UIImage>()
    #endif
    static var entries: [IOSPianoLibraryEntry] { builtInEntries + IOSUserContentStore.loadCustomScoreEntries() }

    private static func makeEntry(
        legacyId: String, shortName: String, viTitle: String, origTitle: String, tradTitle: String, pinyin: String,
        composer: String, performer: String, keyLabel: String, meterLabel: String, bpm: Int, measures: Int,
        keyMeter: String, overview: String, prefix: String, cover: String, addedOrder: Int, sections: [ScoreSectionDef]
    ) -> IOSPianoLibraryEntry {
        let legacy = PianoSheetLibrary.allScores.first { $0.id == legacyId } ?? PianoSheetLibrary.allScores[0]
        let loaded = MusicXmlScoreParser.loadFromBundle(
            id: "FULL_\(prefix.uppercased())", title: "\(viTitle) (\(origTitle))", composer: composer,
            keyAndMeter: keyMeter, prefix: prefix, sections: sections
        )
        let loadedUrtext = MusicXmlScoreParser.loadFromBundle(
            id: "FULL_\(prefix.uppercased())", title: "\(viTitle) (\(origTitle))", composer: composer,
            keyAndMeter: keyMeter, prefix: prefix, sections: sections, urtextMode: true, printedBpm: Double(bpm)
        )
        let fallbackScore = loaded ?? MusicXmlScoreParser.fromSimpleExercise(legacy.fullScoreExercise())
        return IOSPianoLibraryEntry(
            id: legacyId, shortNavName: shortName, vietnameseTitle: viTitle, composer: composer,
            keyAndMeter: keyMeter, overview: overview, pagePrefix: prefix, rawPageCount: legacy.pageCount,
            hasFullMusicXml: loaded != nil,
            fullScore: fallbackScore, urtextScore: loadedUrtext ?? fallbackScore,
            legacyScore: legacy, originalTitle: origTitle, traditionalTitle: tradTitle, pinyin: pinyin,
            performer: performer, keyLabel: keyLabel, meterLabel: meterLabel, bpm: bpm,
            measureCount: measures, coverFileName: cover, addedOrder: addedOrder
        )
    }

    private static func buildAll() -> [IOSPianoLibraryEntry] {
        [
            makeEntry(
                legacyId: "SHEET_LAST_PAGE", shortName: "1. Trang Cuối Cùng (71ô)",
                viTitle: "Trang Cuối Cùng", origTitle: "最后一页", tradTitle: "最後一頁", pinyin: "zui hou yi ye",
                composer: "Giang Thần", performer: "Giang Thần", keyLabel: "Mi trưởng (4#)", meterLabel: "4/4", bpm: 70, measures: 71,
                keyMeter: "Mi trưởng (4 dấu #) • 4/4 • 70 BPM • 71 ô Full",
                overview: "Chép đủ 71 ô nhịp có hoa mỹ, hợp âm rải arpeggio, 2–3 bè độc lập, sóng chạy gam G#7 và đại kết ff.",
                prefix: "last_page", cover: "last_page.png", addedOrder: 1,
                sections: [
                    ScoreSectionDef(id: "LP_S1", title: "Phần 1 — Mở đầu & Đoạn 1", rangeLabel: "Ô 1–13", startMeasure: 1, endMeasure: 13, practiceBpm: 66, guideTip: "Giữ giai điệu hát liền hơi qua các nốt hoa mỹ và đổi pedal sạch."),
                    ScoreSectionDef(id: "LP_S2", title: "Phần 2 — Tiền điệp khúc 1", rangeLabel: "Ô 14–22", startMeasure: 14, endMeasure: 22, practiceBpm: 68, guideTip: "Giữ đều các nốt buộc qua vạch nhịp khi tăng mf→f rồi rit."),
                    ScoreSectionDef(id: "LP_S3", title: "Phần 3 — Điệp khúc 1 & Gian tấu", rangeLabel: "Ô 23–38", startMeasure: 23, endMeasure: 38, practiceBpm: 70, guideTip: "Tách rõ hai bè ở ô 23–26; chắc đảo phách f từ ô 31."),
                    ScoreSectionDef(id: "LP_S4", title: "Phần 4 — Đoạn 2 & Gam G#7", rangeLabel: "Ô 39–54", startMeasure: 39, endMeasure: 54, practiceBpm: 68, guideTip: "Chú ý nốt G♮ tay trái; tập chậm câu móc tam ô 54."),
                    ScoreSectionDef(id: "LP_S5", title: "Phần 5 — Cao trào & Đại kết", rangeLabel: "Ô 55–71", startMeasure: 55, endMeasure: 71, practiceBpm: 68, guideTip: "Thả lỏng vai ở quãng tám đỉnh C#7, chia nhỏ M67–71.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_LANTINGXU", shortName: "2. Lan Đình Tự (55ô)",
                viTitle: "Lan Đình Tự", origTitle: "兰亭序", tradTitle: "蘭亭序", pinyin: "lan ting xu",
                composer: "Châu Kiệt Luân", performer: "Châu Kiệt Luân", keyLabel: "Rê trưởng (2#)", meterLabel: "4/4→2/4", bpm: 76, measures: 55,
                keyMeter: "Rê trưởng (2 dấu #) • 4/4→2/4 • 76 BPM • 55 ô Full",
                overview: "Chép đủ 55 ô nhịp kèm ô lấy đà, hoa tấu đàn tranh 2 bè, đổi khóa Sol/Fa, 8va/8vb và kết D6.",
                prefix: "lantingxu", cover: "lantingxu.png", addedOrder: 2,
                sections: [
                    ScoreSectionDef(id: "LTX_S1", title: "Phần 1 — Mở đầu & Cổ Tranh", rangeLabel: "Ô 1–9", startMeasure: 1, endMeasure: 9, practiceBpm: 72, guideTip: "Vào mượt ở ô lấy đà mf; chú ý câu đàn tranh ô 9."),
                    ScoreSectionDef(id: "LTX_S2", title: "Phần 2 — Phiên khúc 1 & 2", rangeLabel: "Ô 10–25", startMeasure: 10, endMeasure: 25, practiceBpm: 74, guideTip: "Giữ tay trái 2 bè êm đều ở ô 14–16."),
                    ScoreSectionDef(id: "LTX_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 26–32", startMeasure: 26, endMeasure: 32, practiceBpm: 76, guideTip: "Nhấn vang hợp âm nối qua vạch nhịp ô 26→27."),
                    ScoreSectionDef(id: "LTX_S4", title: "Phần 4 — Hộp Nhạc 8va", rangeLabel: "Ô 33–41", startMeasure: 33, endMeasure: 41, practiceBpm: 76, guideTip: "Từ phách 3 ô 33 lên vùng 8va trong trẻo."),
                    ScoreSectionDef(id: "LTX_S5", title: "Phần 5 — Cao trào & Kết D6", rangeLabel: "Ô 42–55", startMeasure: 42, endMeasure: 55, practiceBpm: 76, guideTip: "Ô 44–48 rải móc kép 4 quãng tám mượt.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_RUSH_SUMMER", shortName: "3. Hạ Chí Chưa Tới (138ô)",
                viTitle: "Hạ Chí Chưa Tới", origTitle: "夏至未至", tradTitle: "夏至未至", pinyin: "xia zhi wei zhi",
                composer: "Tuệ Tinh", performer: "Tuệ Tinh", keyLabel: "Rê trưởng (2#)", meterLabel: "2/4", bpm: 71, measures: 138,
                keyMeter: "Rê trưởng (2 dấu #) • 2/4 • 71 BPM • 138 ô Full",
                overview: "Chép đủ 138 ô nhịp song tấu Koto & Cello với âm hình móc kép nắng hạ, bass tie dài và kết rit. pp.",
                prefix: "rush_summer", cover: "rush_summer.png", addedOrder: 3,
                sections: [
                    ScoreSectionDef(id: "RS_S1", title: "Phần 1 — Mở đầu Koto", rangeLabel: "Ô 1–16", startMeasure: 1, endMeasure: 16, practiceBpm: 66, guideTip: "Giữ cổ tay phải thả lỏng cho móc kép đều."),
                    ScoreSectionDef(id: "RS_S2", title: "Phần 2 — Phiên khúc A", rangeLabel: "Ô 17–48", startMeasure: 17, endMeasure: 48, practiceBpm: 70, guideTip: "Ô 17–32 nổi giai điệu Cello tay trái."),
                    ScoreSectionDef(id: "RS_S3", title: "Phần 3 — Phiên khúc B", rangeLabel: "Ô 49–63", startMeasure: 49, endMeasure: 63, practiceBpm: 71, guideTip: "Đánh nhẹ p mẫu rải móc đơn đều tay."),
                    ScoreSectionDef(id: "RS_S4", title: "Phần 4 — Điệp khúc 1", rangeLabel: "Ô 64–105", startMeasure: 64, endMeasure: 105, practiceBpm: 71, guideTip: "M101–105 dồn lực f câu đồng âm A#."),
                    ScoreSectionDef(id: "RS_S5", title: "Phần 5 — Vĩ thanh", rangeLabel: "Ô 106–138", startMeasure: 106, endMeasure: 138, practiceBpm: 68, guideTip: "Đỉnh M119–120 rồi dịu dần rit. tới ô 138.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_FLORAL_SEA", shortName: "4. Hoa Hải (83ô)",
                viTitle: "Hoa Hải", origTitle: "花海", tradTitle: "花海", pinyin: "hua hai",
                composer: "Châu Kiệt Luân", performer: "Châu Kiệt Luân", keyLabel: "La trưởng (3#)", meterLabel: "4/4→2/4", bpm: 79, measures: 83,
                keyMeter: "La trưởng (3 dấu #) • 4/4→2/4 • 79 BPM • 83 ô Full",
                overview: "Chép đủ 83 ô nhịp, chuẩn ♪=158, đầy đủ Ped.*, arpeggio, cao trào quãng 8 và kết 8va.",
                prefix: "floral_sea", cover: "floral_sea.png", addedOrder: 4,
                sections: [
                    ScoreSectionDef(id: "FS_S1", title: "Phần 1 — Khúc dạo đầu", rangeLabel: "Ô 1–8", startMeasure: 1, endMeasure: 8, practiceBpm: 76, guideTip: "Giữ đều 79 BPM, nhấn rõ các nốt nối."),
                    ScoreSectionDef(id: "FS_S2", title: "Phần 2 — Phiên khúc 1", rangeLabel: "Ô 9–25", startMeasure: 9, endMeasure: 25, practiceBpm: 78, guideTip: "Nghe rõ chuyển màu D→Dm (F♮4)."),
                    ScoreSectionDef(id: "FS_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 26–40", startMeasure: 26, endMeasure: 40, practiceBpm: 79, guideTip: "Nổi bè trên tay phải; tập kỹ B/D# ô 31."),
                    ScoreSectionDef(id: "FS_S4", title: "Phần 4 — Giang tấu", rangeLabel: "Ô 41–56", startMeasure: 41, endMeasure: 56, practiceBpm: 79, guideTip: "Tập chậm bass bán cung ô 46–47."),
                    ScoreSectionDef(id: "FS_S5", title: "Phần 5 — Kết 8va", rangeLabel: "Ô 57–83", startMeasure: 57, endMeasure: 83, practiceBpm: 76, guideTip: "Thả lỏng cổ tay đoạn quãng tám M57–70.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_NOT_WORTH_HEARTBREAK", shortName: "5. Không Đáng Đau Lòng (52ô)",
                viTitle: "Không Đáng Đau Lòng", origTitle: "他不值得你心碎", tradTitle: "他不值得你心碎", pinyin: "ta bu zhi de ni xin sui",
                composer: "Trần Mặc Nhất • Tiểu Thất", performer: "Trần Mặc Nhất", keyLabel: "Fa# trưởng (6#)", meterLabel: "2/4→4/4", bpm: 65, measures: 52,
                keyMeter: "Fa# trưởng (6 dấu #) • 2/4→4/4 • 65 BPM • 52 ô Full",
                overview: "Chép đủ 52 ô nhịp trên 6 dấu thăng kèm đổi nhịp 2/4→4/4, đổi khóa Sol/Fa và kết pp.",
                prefix: "not_worth", cover: "not_worth.png", addedOrder: 5,
                sections: [
                    ScoreSectionDef(id: "NW_S1", title: "Phần 1 — Mở đầu", rangeLabel: "Ô 1–5", startMeasure: 1, endMeasure: 5, practiceBpm: 60, guideTip: "Chú ý móc kép mở đầu và E♮5 (ô 3)."),
                    ScoreSectionDef(id: "NW_S2", title: "Phần 2 — Phiên khúc 1", rangeLabel: "Ô 6–13", startMeasure: 6, endMeasure: 13, practiceBpm: 63, guideTip: "Chú ý dấu thăng kép F##4 ở ô 11."),
                    ScoreSectionDef(id: "NW_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 14–25", startMeasure: 14, endMeasure: 25, practiceBpm: 65, guideTip: "Nâng nổi giai điệu cao nhất tay phải."),
                    ScoreSectionDef(id: "NW_S4", title: "Phần 4 — Điệp khúc 2", rangeLabel: "Ô 26–37", startMeasure: 26, endMeasure: 37, practiceBpm: 65, guideTip: "Thay pedal dứt khoát phách 1 và 3."),
                    ScoreSectionDef(id: "NW_S5", title: "Phần 5 — Khúc kết", rangeLabel: "Ô 38–52", startMeasure: 38, endMeasure: 52, practiceBpm: 62, guideTip: "Dịu mp ô 38–41 rồi chậm dần rit.")
                ]
            )
        ]
    }

    private static func loadCatalogEntries(startOrder: Int) -> [IOSPianoLibraryEntry] {
        guard let url = MusicXmlScoreParser.resolveBundleUrl(name: "catalog", ext: "json", subdirs: ["Scores", nil]),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = root["scores"] as? [[String: Any]] else { return [] }
        let fallback = PianoSheetLibrary.allScores[0]
        return list.enumerated().compactMap { idx, obj in
            guard let slug = obj["slug"] as? String, !slug.isEmpty else { return nil }
            let vi = (obj["vietnameseTitle"] as? String) ?? (obj["title"] as? String) ?? slug
            let orig = (obj["originalTitle"] as? String) ?? ""
            let trad = (obj["traditionalTitle"] as? String) ?? orig
            let pinyin = (obj["pinyin"] as? String) ?? ""
            let composer = (obj["composer"] as? String) ?? "Bản nhạc thêm mới"
            let performer = (obj["performer"] as? String) ?? ""
            let keySig = (obj["keySignature"] as? String) ?? "—"
            let timeSig = (obj["timeSignature"] as? String) ?? "4/4"
            let bpm = (obj["bpm"] as? Int) ?? 72
            let measures = (obj["measures"] as? Int) ?? 0
            let keyMeter = (obj["keyAndMeter"] as? String) ?? "\(keySig) • \(timeSig) • \(bpm) BPM"
            let overview = (obj["overview"] as? String) ?? "Bản nhạc chép qua skill tao-nhac-piano."
            let cover = (obj["coverImage"] as? String) ?? "\(slug).png"
            let secArr = (obj["sections"] as? [[String: Any]]) ?? []
            let secs: [ScoreSectionDef] = secArr.enumerated().compactMap { sIdx, s in
                let sm = (s["startMeasure"] as? Int) ?? 1; let em = (s["endMeasure"] as? Int) ?? max(sm, measures)
                return ScoreSectionDef(id: "\(slug.uppercased())_S\(sIdx + 1)", title: (s["title"] as? String) ?? "Đoạn \(sIdx + 1)", rangeLabel: "Ô \(sm)–\(em)", startMeasure: sm, endMeasure: em, practiceBpm: (s["bpm"] as? Int) ?? bpm, guideTip: (s["focus"] as? String) ?? "")
            }
            let fullTitle = orig.isEmpty ? vi : "\(vi) (\(orig))"
            guard let loaded = MusicXmlScoreParser.loadFromBundle(id: "FULL_\(slug.uppercased())", title: fullTitle, composer: composer, keyAndMeter: keyMeter, prefix: slug, sections: secs) else { return nil }
            let loadedUrtext = MusicXmlScoreParser.loadFromBundle(id: "FULL_\(slug.uppercased())", title: fullTitle, composer: composer, keyAndMeter: keyMeter, prefix: slug, sections: secs, urtextMode: true, printedBpm: Double(bpm))
            let credit = (!performer.isEmpty && performer != composer && !composer.contains(performer)) ? "\(performer) • \(composer)" : composer
            return IOSPianoLibraryEntry(
                id: (obj["id"] as? String) ?? "SHEET_\(slug.uppercased())", shortNavName: (obj["shortNavName"] as? String) ?? vi,
                vietnameseTitle: vi, composer: credit, keyAndMeter: keyMeter, overview: overview, pagePrefix: slug,
                rawPageCount: max(1, loaded.engravedPageNames.count), hasFullMusicXml: true, fullScore: loaded, urtextScore: loadedUrtext ?? loaded, legacyScore: fallback,
                originalTitle: orig, traditionalTitle: trad, pinyin: pinyin, performer: performer, keyLabel: keySig, meterLabel: timeSig,
                bpm: bpm, measureCount: measures > 0 ? measures : loaded.totalMeasures, coverFileName: cover, addedOrder: startOrder + idx
            )
        }
    }

    #if canImport(UIKit)
    static func loadEngravedImage(fileName: String) -> UIImage? {
        let key = fileName as NSString
        if let hit = imageCache.object(forKey: key) { return hit }
        var loaded: UIImage?
        if FileManager.default.fileExists(atPath: fileName), let custom = UIImage(contentsOfFile: fileName) {
            loaded = custom
        } else {
            let base = (fileName as NSString).deletingPathExtension
            let ext = (fileName as NSString).pathExtension
            if let url = MusicXmlScoreParser.resolveBundleUrl(name: base, ext: ext.isEmpty ? "png" : ext, subdirs: ["Scores/Engraved", "Alfred/Engraved", "Engraved", nil]) {
                loaded = UIImage(contentsOfFile: url.path)
            }
        }
        if let loaded { imageCache.setObject(loaded, forKey: key) }
        return loaded
    }
    #endif
}
