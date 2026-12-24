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
    let legacyScore: PianoSheetScore
}

enum IOSPianoScoreRegistry {
    private static let builtInEntries: [IOSPianoLibraryEntry] = buildAll()
    static var entries: [IOSPianoLibraryEntry] { builtInEntries + IOSUserContentStore.loadCustomScoreEntries() }

    private static func makeEntry(
        legacyId: String, shortName: String, title: String, composer: String,
        keyMeter: String, overview: String, prefix: String, sections: [ScoreSectionDef]
    ) -> IOSPianoLibraryEntry {
        let legacy = PianoSheetLibrary.allScores.first { $0.id == legacyId } ?? PianoSheetLibrary.allScores[0]
        let loaded = MusicXmlScoreParser.loadFromBundle(
            id: "FULL_\(prefix.uppercased())", title: title, composer: composer,
            keyAndMeter: keyMeter, prefix: prefix, sections: sections
        )
        return IOSPianoLibraryEntry(
            id: legacyId, shortNavName: shortName, vietnameseTitle: title, composer: composer,
            keyAndMeter: keyMeter, overview: overview, pagePrefix: prefix, rawPageCount: legacy.pageCount,
            hasFullMusicXml: loaded != nil,
            fullScore: loaded ?? MusicXmlScoreParser.fromSimpleExercise(legacy.fullScoreExercise()),
            legacyScore: legacy
        )
    }

    private static func buildAll() -> [IOSPianoLibraryEntry] {
        [
            makeEntry(
                legacyId: "SHEET_LAST_PAGE", shortName: "1. Trang Cuối Cùng (71ô)",
                title: "Trang Cuối Cùng (最后一页)", composer: "Giang Thần (江晨)",
                keyMeter: "Mi trưởng (4 dấu #) • 4/4 • 70 BPM • 71 ô Full",
                overview: "Chép đủ 71 ô nhịp có hoa mỹ, hợp âm rải arpeggio, 2–3 bè độc lập, sóng chạy gam G#7 và đại kết ff.",
                prefix: "last_page",
                sections: [
                    ScoreSectionDef(id: "LP_S1", title: "Phần 1 — Mở đầu & Đoạn 1", rangeLabel: "Ô 1–13 • Tự sự có hoa mỹ", startMeasure: 1, endMeasure: 13, practiceBpm: 66, guideTip: "Giữ giai điệu hát liền hơi qua các nốt hoa mỹ và đổi pedal sạch mỗi phách 3."),
                    ScoreSectionDef(id: "LP_S2", title: "Phần 2 — Tiền điệp khúc 1", rangeLabel: "Ô 14–22 • Nối vạch nhịp & rit.", startMeasure: 14, endMeasure: 22, practiceBpm: 68, guideTip: "Giữ đều các nốt buộc qua vạch nhịp khi tăng cường độ mf→f rồi rit. ở ô 21–22."),
                    ScoreSectionDef(id: "LP_S3", title: "Phần 3 — Điệp khúc 1 & Gian tấu", rangeLabel: "Ô 23–38 • Tách 2 bè & đảo phách", startMeasure: 23, endMeasure: 38, practiceBpm: 70, guideTip: "Ô 23–26 đánh trong trẻo mp tách rõ hai bè; từ ô 31 đánh chắc đảo phách f."),
                    ScoreSectionDef(id: "LP_S4", title: "Phần 4 — Đoạn 2 & Chạy gam G#7", rangeLabel: "Ô 39–54 • Bán cung & móc tam ff", startMeasure: 39, endMeasure: 54, practiceBpm: 68, guideTip: "Chú ý nốt G♮ tay trái (ô 44, 48, 53); tập chậm riêng câu chạy móc tam ô 54."),
                    ScoreSectionDef(id: "LP_S5", title: "Phần 5 — Cao trào & Đại kết", rangeLabel: "Ô 55–71 • Quãng tám fff & arpeggio", startMeasure: 55, endMeasure: 71, practiceBpm: 68, guideTip: "Thả lỏng vai ở chuỗi quãng tám đỉnh C#7, chia nhỏ sóng arpeggio M67–71.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_LANTINGXU", shortName: "2. Lan Đình Tự (55ô)",
                title: "Lan Đình Tự (兰亭序)", composer: "Châu Kiệt Luân (周杰伦)",
                keyMeter: "Rê trưởng (2 dấu #) • 4/4→2/4 • 76 BPM • 55 ô Full",
                overview: "Chép đủ 55 ô nhịp kèm ô lấy đà, hoa tấu đàn tranh 2 bè, đổi khóa Sol/Fa, 8va/8vb, rải 4 quãng tám và kết D6.",
                prefix: "lantingxu",
                sections: [
                    ScoreSectionDef(id: "LTX_S1", title: "Phần 1 — Mở đầu & Cổ Tranh", rangeLabel: "Ô 1–9 • Ô lấy đà & luyến 2 bè", startMeasure: 1, endMeasure: 9, practiceBpm: 72, guideTip: "Vào mượt ở ô lấy đà mf; chú ý màu D9/C♮→Bm(maj7) ở ô 6 và câu đàn tranh ô 9."),
                    ScoreSectionDef(id: "LTX_S2", title: "Phần 2 — Phiên khúc 1 & 2", rangeLabel: "Ô 10–25 • Bass Canon & 2 bè LH", startMeasure: 10, endMeasure: 25, practiceBpm: 74, guideTip: "Giữ tay trái 2 bè êm đều ở ô 14–16 và mở dần crescendo ở ô 24."),
                    ScoreSectionDef(id: "LTX_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 26–32 • Nối vạch nhịp forte", startMeasure: 26, endMeasure: 32, practiceBpm: 76, guideTip: "Chú ý hợp âm nối [A#4,E5] qua vạch nhịp ô 26→27 và ô 30→31, nhấn vang f."),
                    ScoreSectionDef(id: "LTX_S4", title: "Phần 4 — Hộp Nhạc 8va", rangeLabel: "Ô 33–41 • 8va & tay trái khóa Sol", startMeasure: 33, endMeasure: 41, practiceBpm: 76, guideTip: "Từ phách 3 ô 33 lên vùng 8va trong trẻo, tay trái đổi khóa Sol (ô 34–39)."),
                    ScoreSectionDef(id: "LTX_S5", title: "Phần 5 — Cao trào & Kết D6", rangeLabel: "Ô 42–55 • Rải 4 quãng tám & D6", startMeasure: 42, endMeasure: 55, practiceBpm: 76, guideTip: "Ô 43 dồn lực 8vb, ô 44–48 rải móc kép 4 quãng tám mượt rồi kết D6 ở ô 55.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_RUSH_SUMMER", shortName: "3. Hạ Chí Chưa Tới (138ô)",
                title: "Hạ Chí Chưa Tới (夏至未至)", composer: "Tuệ Tinh (彗星)",
                keyMeter: "Rê trưởng (2 dấu #) • 2/4 • 71 BPM • 138 ô Full",
                overview: "Chép đủ 138 ô nhịp song tấu Koto & Cello với âm hình móc kép nắng hạ, bass ngân tie dài và kết rit. pp.",
                prefix: "rush_summer",
                sections: [
                    ScoreSectionDef(id: "RS_S1", title: "Phần 1 — Mở đầu Koto", rangeLabel: "Ô 1–16 • Móc kép nắng hạ", startMeasure: 1, endMeasure: 16, practiceBpm: 66, guideTip: "Giữ cổ tay phải thả lỏng cho móc kép đều; đổi pedal sạch mỗi 2 ô theo bass ngân."),
                    ScoreSectionDef(id: "RS_S2", title: "Phần 2 — Phiên khúc A", rangeLabel: "Ô 17–48 • Cello & Koto đối đáp", startMeasure: 17, endMeasure: 48, practiceBpm: 70, guideTip: "Ô 17–32 nhấn giai điệu Cello tay trái; từ ô 33 trao giai điệu sang tay phải mf."),
                    ScoreSectionDef(id: "RS_S3", title: "Phần 3 — Phiên khúc B", rangeLabel: "Ô 49–63 • Rải Canon nhẹ p", startMeasure: 49, endMeasure: 63, practiceBpm: 71, guideTip: "Đánh nhẹ p mẫu rải móc đơn tay phải đều tay, tách rõ câu hát tay trái."),
                    ScoreSectionDef(id: "RS_S4", title: "Phần 4 — Điệp khúc 1 & A#", rangeLabel: "Ô 64–105 • Đỉnh B5 & cao trào f", startMeasure: 64, endMeasure: 105, practiceBpm: 71, guideTip: "M64–80 giữ nền mềm cho đỉnh B5; M101–105 dồn lực f cho câu đồng âm dấu hóa A#."),
                    ScoreSectionDef(id: "RS_S5", title: "Phần 5 — Điệp khúc cuối", rangeLabel: "Ô 106–138 • Cao trào → rit. pp", startMeasure: 106, endMeasure: 138, practiceBpm: 68, guideTip: "Đẩy cảm xúc đỉnh M119–120 rồi dịu dần về p ở M123 và chậm dần rit. tới ô 138.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_FLORAL_SEA", shortName: "4. Hoa Hải (83ô)",
                title: "Hoa Hải (花海 — Biển Hoa)", composer: "Châu Kiệt Luân (周杰伦)",
                keyMeter: "La trưởng (3 dấu #) • 4/4→2/4 • 79 BPM (♪=158) • 83 ô Full",
                overview: "Chép đủ 83 ô nhịp (soạn andycoolboy), chuẩn ♪=158, đầy đủ Ped.*, arpeggio, cao trào quãng 8 và kết 8va.",
                prefix: "floral_sea",
                sections: [
                    ScoreSectionDef(id: "FS_S1", title: "Phần 1 — Khúc dạo đầu", rangeLabel: "Ô 1–8 • Nốt nối & Ped.*", startMeasure: 1, endMeasure: 8, practiceBpm: 76, guideTip: "Giữ đều 79 BPM (♪=158), nhấn rõ các nốt nối qua vạch nhịp và rải B trưởng ô 7."),
                    ScoreSectionDef(id: "FS_S2", title: "Phần 2 — Phiên khúc 1", rangeLabel: "Ô 9–25 • Hoa mỹ & đổi màu F♮4", startMeasure: 9, endMeasure: 25, practiceBpm: 78, guideTip: "Vào nhẹ mp sau chùm hoa mỹ ô 9; nghe rõ chuyển màu D→Dm (F♮4) ở ô 14, 22."),
                    ScoreSectionDef(id: "FS_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 26–40 • Quãng đôi vang sáng f", startMeasure: 26, endMeasure: 40, practiceBpm: 79, guideTip: "Đẩy âm lượng f nổi bè trên tay phải; tập kỹ đoạn chuyển B/D# ở ô 31."),
                    ScoreSectionDef(id: "FS_S4", title: "Phần 4 — Giang tấu & Verse 2", rangeLabel: "Ô 41–56 • Bass bán cung & arpeggio", startMeasure: 41, endMeasure: 56, practiceBpm: 79, guideTip: "Tập chậm bass đi xuống nửa cung (ô 46–47), rồi hạ mf và rải đi lên ở ô 55."),
                    ScoreSectionDef(id: "FS_S5", title: "Phần 5 — Cao trào & Kết 8va", rangeLabel: "Ô 57–83 • Quãng 8 A6 & hộp nhạc", startMeasure: 57, endMeasure: 83, practiceBpm: 76, guideTip: "Thả lỏng cổ tay đoạn quãng tám M57–70; từ ô 73 lên 8va, rit. từ ô 80.")
                ]
            ),
            makeEntry(
                legacyId: "SHEET_NOT_WORTH_HEARTBREAK", shortName: "5. Không Đáng Đau Lòng (52ô)",
                title: "Không Đáng Để Đau Lòng (他不值得你心碎)", composer: "Trần Mặc Nhất • Tiểu Thất",
                keyMeter: "Fa# trưởng (6 dấu #) • 2/4→4/4 • 65 BPM • 52 ô Full",
                overview: "Chép đủ 52 ô nhịp trên 6 dấu thăng kèm đổi nhịp 2/4→4/4, đổi khóa Sol/Fa, E♮/D♮/F## và kết pp.",
                prefix: "not_worth",
                sections: [
                    ScoreSectionDef(id: "NW_S1", title: "Phần 1 — Mở đầu (Intro)", rangeLabel: "Ô 1–5 • Đổi nhịp 2/4→4/4 & Bm(maj7)", startMeasure: 1, endMeasure: 5, practiceBpm: 60, guideTip: "Chú ý móc kép C#6–B5–A#5–B5 và dấu hoàn nguyên E♮5 (ô 3), D♮5 (ô 5)."),
                    ScoreSectionDef(id: "NW_S2", title: "Phần 2 — Phiên khúc 1", rangeLabel: "Ô 6–13 • Tự sự mp & F##4 (x)", startMeasure: 6, endMeasure: 13, practiceBpm: 63, guideTip: "Giữ tay trái êm ấm theo pedal nửa ô; chú ý dấu thăng kép F##4 (x) ở ô 11."),
                    ScoreSectionDef(id: "NW_S3", title: "Phần 3 — Điệp khúc 1", rangeLabel: "Ô 14–25 • Rải 16th hai tay & Bm", startMeasure: 14, endMeasure: 25, practiceBpm: 65, guideTip: "Nâng nổi giai điệu cao nhất tay phải, nhấn hợp âm Bm (D♮5/D♮4) ở ô 21."),
                    ScoreSectionDef(id: "NW_S4", title: "Phần 4 — Phiên khúc & ĐK 2", rangeLabel: "Ô 26–37 • Trở lại chủ đề & cầu nối", startMeasure: 26, endMeasure: 37, practiceBpm: 65, guideTip: "Đệm tay trái móc kép đều tay, dẫm thay pedal dứt khoát ở phách 1 và 3."),
                    ScoreSectionDef(id: "NW_S5", title: "Phần 5 — ĐK 3 & Khúc kết", rangeLabel: "Ô 38–52 • Lắng mp → f → rit. pp", startMeasure: 38, endMeasure: 52, practiceBpm: 62, guideTip: "Ô 38–41 buông nhẹ mp, bùng nổ lại ô 42–44 rồi giảm dần rit. ở ô 50–52.")
                ]
            )
        ]
    }

    #if canImport(UIKit)
    static func loadEngravedImage(fileName: String) -> UIImage? {
        if FileManager.default.fileExists(atPath: fileName), let custom = UIImage(contentsOfFile: fileName) {
            return custom
        }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let url = MusicXmlScoreParser.resolveBundleUrl(name: base, ext: ext.isEmpty ? "png" : ext, subdirs: ["Scores/Engraved", "Engraved", nil]) {
            return UIImage(contentsOfFile: url.path)
        }
        return nil
    }
    #endif
}
