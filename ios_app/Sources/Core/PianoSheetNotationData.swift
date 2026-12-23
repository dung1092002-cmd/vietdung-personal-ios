import Foundation

/// Offline musical arrangements extracted directly from the 5 scores (53 pages) in `sheet piano/`,
/// divided into 20 bite-sized progressive lessons (Intro -> Verse -> Chorus -> Finale) for easy two-hand learning.
enum PianoSheetNotationData {
    static let scores: [PianoSheetScore] = [
        // 1. 江晨 - 最后一页 (Trang Cuối Cùng) — E Major (4 sharps: F#, C#, G#, D#), 4/4, 70 BPM, 17 pages
        PianoSheetScore(
            id: "SHEET_LAST_PAGE",
            vietnameseTitle: "Trang Cuối Cùng (最后一页)",
            originalTitle: "江晨 — 最后一页",
            composerAndArtist: "Giang Thần (江晨)",
            keyAndMeter: "Mi trưởng (4 dấu #) • Nhịp 4/4 • 70 BPM",
            nativeTempoBpm: 70,
            pagePrefix: "last_page",
            pageCount: 17,
            overview: "Bản ballad C-Pop sâu lắng giọng Mi trưởng; tay trái rải hợp âm quãng 8–10 mềm mại nâng đỡ giai điệu tự sự.",
            segments: [
                PianoSheetLessonSegment(
                    id: "LP_S1", title: "Bài 1.1 — Câu dạo mở đầu", pageRangeLabel: "Trang 1 (Ô 1–7)",
                    startPage: 1, endPage: 1, practiceBpm: 62,
                    guideTip: "Vào nhẹ từ nốt Si3 – Mi4 – Sol#4, tay trái rải E – B – C#m giữ Pedal mỗi 2 phách",
                    notationTokens: "59:0.5 64:0.5 68:1 68+40:1 71+47:0.5 68+52:0.5 66+39:1 64+47:1 63+44:0.5 64:0.5 66+37:1 68+44:0.5 71+49:0.5 68:1 64+45:1 66+52:0.5 68:0.5 68+40:2"
                ),
                PianoSheetLessonSegment(
                    id: "LP_S2", title: "Bài 1.2 — Đoạn hát chính (Verse mp)", pageRangeLabel: "Trang 2–5 (Ô 8–23)",
                    startPage: 2, endPage: 5, practiceBpm: 66,
                    guideTip: "Tay phải giữ tiếng hát liền hơi (legato), tay trái đệm C#m – G#m – A – B",
                    notationTokens: "68+40:1 68+47:0.5 69+52:0.5 68:1 66+47:0.5 64:0.5 64+49:1 63+56:0.5 64:0.5 66+44:1.5 64:0.5 64+45:1 68+52:0.5 71:0.5 69+42:1 68:0.5 66:0.5 66+47:2"
                ),
                PianoSheetLessonSegment(
                    id: "LP_S3", title: "Bài 1.3 — Điệp khúc cảm xúc", pageRangeLabel: "Trang 6–12 (Ô 24–49)",
                    startPage: 6, endPage: 12, practiceBpm: 70,
                    guideTip: "Tay phải đánh hợp âm rải nhẹ E5 – B4 – G#4, nhấn rõ đỉnh giai điệu Si5 – Đô#5",
                    notationTokens: "71,76+40:1 75+47:0.5 76+52:0.5 78+47:1 76:0.5 75:0.5 73,76+49:1 71+56:0.5 73:0.5 75+44:1.5 71:0.5 73+45:1 76+52:0.5 75:0.5 73+42:1 71:0.5 69:0.5 71+47:2"
                ),
                PianoSheetLessonSegment(
                    id: "LP_S4", title: "Bài 1.4 — Cao trào ff & Kết bài", pageRangeLabel: "Trang 13–17 (Ô 50–71)",
                    startPage: 13, endPage: 17, practiceBpm: 68,
                    guideTip: "Tay trái chạy arpeggio rộng lên xuống, kết bằng hợp âm Mi trưởng trầm ấm ngân dài",
                    notationTokens: "76,80+40:1 78+47:0.5 80+52:0.5 83+56:1 80:1 78,81+45:1 76+52:0.5 75:0.5 76+47:1.5 73:0.5 71,76+40:1.5 68+47:0.5 66+47:1 64,68,71+40:3"
                )
            ]
        ),

        // 2. 周杰伦 - 兰亭序 (Lan Đình Tự) — D Major (2 sharps: F#, C#), 4/4, 76 BPM, 8 pages
        PianoSheetScore(
            id: "SHEET_LANTINGXU",
            vietnameseTitle: "Lan Đình Tự (兰亭序)",
            originalTitle: "周杰伦 — 兰亭序",
            composerAndArtist: "Châu Kiệt Luân (周杰伦)",
            keyAndMeter: "Rê trưởng (2 dấu #) • Nhịp 4/4 • 76 BPM",
            nativeTempoBpm: 76,
            pagePrefix: "lantingxu",
            pageCount: 8,
            overview: "Giai điệu Trung Hoa cổ phong ngũ cung (Rê – Mi – Fa# – La – Si) uyển chuyển như nét bút thư pháp.",
            segments: [
                PianoSheetLessonSegment(
                    id: "LT_S1", title: "Bài 2.1 — Khúc dạo cổ phong", pageRangeLabel: "Trang 1 (Ô 1–7)",
                    startPage: 1, endPage: 1, practiceBpm: 68,
                    guideTip: "Láy nhẹ La4 – Si4 – Rê5 trên nền bass Bm – F#m – G – D",
                    notationTokens: "69:0.5 71:0.5 74+47:1.5 73+54:0.5 71+45:1 69:1 66+43:1.5 69+50:0.5 71+38:1 69+45:1 74+47:1.5 76+54:0.5 78+45:1 76:0.5 74:0.5 73+45:2"
                ),
                PianoSheetLessonSegment(
                    id: "LT_S2", title: "Bài 2.2 — Đoạn A ngũ cung mượt", pageRangeLabel: "Trang 2–3 (Ô 8–22)",
                    startPage: 2, endPage: 3, practiceBpm: 72,
                    guideTip: "Thả lỏng cổ tay phải ở các quãng 3 và quãng 4 đi lên F#4 – A4 – B4 – D5",
                    notationTokens: "66+50:1 69+57:0.5 71:0.5 69+45:1.5 66:0.5 64+47:1 66+54:0.5 69:0.5 66+42:1.5 62:0.5 64+43:1 66+50:0.5 69:0.5 71+40:1 69:0.5 66:0.5 69+45:2"
                ),
                PianoSheetLessonSegment(
                    id: "LT_S3", title: "Bài 2.3 — Điệp khúc Lan Đình", pageRangeLabel: "Trang 4–6 (Ô 23–44)",
                    startPage: 4, endPage: 6, practiceBpm: 76,
                    guideTip: "Giai điệu vút lên quãng 5 Rê5 – La5, tay trái đi bass G2 – A2 – F#2 – B2 vững vàng",
                    notationTokens: "74+43:1 78+50:0.5 81:0.5 78+45:1 76+52:0.5 74:0.5 73+42:1 74+49:0.5 76:0.5 74+47:1.5 71:0.5 69+43:1 71+50:0.5 74:0.5 76+40:1 74:0.5 73:0.5 74+38:2.5"
                ),
                PianoSheetLessonSegment(
                    id: "LT_S4", title: "Bài 2.4 — Cao trào quãng tám & Kết", pageRangeLabel: "Trang 7–8 (Ô 45–55)",
                    startPage: 7, endPage: 8, practiceBpm: 72,
                    guideTip: "Tay phải điểm quãng tám sáng trong rồi lắng dần về hợp âm Rê trưởng cuối bài",
                    notationTokens: "78,86+43:1 76,85+45:1 74,81+42:1 71,78+47:1 69,76+43:1 66,74+45:1 64+43:0.5 66:0.5 69+45:1 66,69,74+38:3"
                )
            ]
        ),

        // 3. 夏至未至 (Hạ Chí Chưa Tới) — D Major (2 sharps), 2/4, 71 BPM, 9 pages
        PianoSheetScore(
            id: "SHEET_RUSH_SUMMER",
            vietnameseTitle: "Hạ Chí Chưa Tới (夏至未至)",
            originalTitle: "彗星 — 夏至未至",
            composerAndArtist: "Tuệ Tinh (彗星)",
            keyAndMeter: "Rê trưởng (2 dấu #) • Nhịp 2/4 • 71 BPM",
            nativeTempoBpm: 71,
            pagePrefix: "rush_summer",
            pageCount: 9,
            overview: "Nhạc phim thanh xuân trong trẻo nhịp 2/4; mở đầu bằng âm hình móc kép lặp như nắng mùa hạ.",
            segments: [
                PianoSheetLessonSegment(
                    id: "RS_S1", title: "Bài 3.1 — Âm hình móc kép nắng hạ", pageRangeLabel: "Trang 1–2 (Ô 1–17)",
                    startPage: 1, endPage: 2, practiceBpm: 62,
                    guideTip: "Đánh đều cổ tay nhóm 4 móc kép La4 – Rê4 – Mi4 – Rê4 trên nền trầm giữ dài",
                    notationTokens: "69+54:0.5 62:0.5 64:0.5 62:0.5 69+55:0.5 62:0.5 73:0.5 74:0.5 69+57:0.5 62:0.5 64:0.5 62:0.5 69+54:0.5 73:0.5 74:1"
                ),
                PianoSheetLessonSegment(
                    id: "RS_S2", title: "Bài 3.2 — Giai điệu kỷ niệm", pageRangeLabel: "Trang 2–4 (Ô 18–45)",
                    startPage: 2, endPage: 4, practiceBpm: 68,
                    guideTip: "Chuyển sang giai điệu nốt trắng – nốt đen giản dị, nghe rõ bè trầm đối đáp ở tay trái",
                    notationTokens: "66+50:1 64+45:1 62+47:1.5 64:0.5 66+43:1 69+50:1 67+45:2 66+50:1 69+45:1 74+47:1.5 73:0.5 71+43:1 69+45:1 66+38:2"
                ),
                PianoSheetLessonSegment(
                    id: "RS_S3", title: "Bài 3.3 — Điệp khúc thanh xuân", pageRangeLabel: "Trang 5–7 (Ô 46–105)",
                    startPage: 5, endPage: 7, practiceBpm: 71,
                    guideTip: "Tay phải lên quãng cao Rê5 – Fa#5 – Sol5, tay trái rải quãng 5 đều đặn",
                    notationTokens: "74+43:1 78+50:0.5 79:0.5 78+45:1 76+52:0.5 74:0.5 73+42:1 74+49:1 71+47:1.5 69:0.5 67+43:1 71+50:0.5 74:0.5 73+45:1 69:1 74+38:2"
                ),
                PianoSheetLessonSegment(
                    id: "RS_S4", title: "Bài 3.4 — Khúc vĩ thanh êm dịu (p)", pageRangeLabel: "Trang 8–9 (Ô 106–138)",
                    startPage: 8, endPage: 9, practiceBpm: 66,
                    guideTip: "Giảm dần âm lượng (diminuendo) ở trang 8–9, giữ nhịp thở tự nhiên tới nốt Rê kết",
                    notationTokens: "74+50:1 71+43:1 69+45:1 66+42:1 67+43:1 64+45:1 62,66,69+38:3"
                )
            ]
        ),

        // 4. 周杰伦 - 花海 (Hoa Hải) — A Major (3 sharps: F#, C#, G#), 4/4, 158->88 practice BPM, 10 pages
        PianoSheetScore(
            id: "SHEET_FLORAL_SEA",
            vietnameseTitle: "Hoa Hải (花海 — Biển Hoa)",
            originalTitle: "周杰伦 — 花海",
            composerAndArtist: "Châu Kiệt Luân (周杰伦)",
            keyAndMeter: "La trưởng (3 dấu #) • Nhịp 4/4 • Tập êm 88 BPM",
            nativeTempoBpm: 92,
            pagePrefix: "floral_sea",
            pageCount: 10,
            overview: "Bản tình ca giọng La trưởng rực rỡ với tiếng Pedal ngân vang và đoạn kết 8va lung linh.",
            segments: [
                PianoSheetLessonSegment(
                    id: "FS_S1", title: "Bài 4.1 — Câu dạo mở màn có Pedal", pageRangeLabel: "Trang 1 (Ô 1–8)",
                    startPage: 1, endPage: 1, practiceBpm: 84,
                    guideTip: "Dẫm mới Pedal ở đầu mỗi ô nhịp La trưởng – Mi trưởng – Fa# thứ – Đô# thứ",
                    notationTokens: "69:0.5 71:0.5 73+45:1.5 76+52:0.5 73+57:1 71:1 73+40:1.5 71+47:0.5 69+52:1 68:1 69+42:1.5 73+49:0.5 76+54:1 74:1 73+44:2 71+40:2"
                ),
                PianoSheetLessonSegment(
                    id: "FS_S2", title: "Bài 4.2 — Đoạn A trữ tình", pageRangeLabel: "Trang 2–4 (Ô 9–32)",
                    startPage: 2, endPage: 4, practiceBpm: 88,
                    guideTip: "Giai điệu Mi4 – La4 – Si4 – Đô#5 ấm áp, giữ tay trái nhẹ hơn tay phải 30%",
                    notationTokens: "64:0.5 69+45:1 71+52:0.5 73:1 71+40:1 69+47:0.5 68:0.5 69+42:1.5 66+49:0.5 64+38:1 69+45:1 71+40:1.5 73+47:0.5 69+45:2.5"
                ),
                PianoSheetLessonSegment(
                    id: "FS_S3", title: "Bài 4.3 — Điệp khúc Biển Hoa", pageRangeLabel: "Trang 5–8 (Ô 33–68)",
                    startPage: 5, endPage: 8, practiceBpm: 92,
                    guideTip: "Mở rộng cánh tay ở bước nhảy lên La5 (A5), tay trái rải D2 – E2 – C#2 – F#2 – B1 – E2 – A1",
                    notationTokens: "73+45:1 76+52:1 81+38:1.5 80+45:0.5 78+40:1 76+47:1 73+37:1.5 76+44:0.5 78+42:1 76+49:1 74+38:1.5 73+45:0.5 71+40:1.5 73:0.5 69+45:2.5"
                ),
                PianoSheetLessonSegment(
                    id: "FS_S4", title: "Bài 4.4 — Đoạn kết 8va lung linh", pageRangeLabel: "Trang 9–10 (Ô 69–83)",
                    startPage: 9, endPage: 10, practiceBpm: 84,
                    guideTip: "Chơi ở quãng cao 8va sáng như chuông nhỏ và chậm dần (rit.) ở 3 ô nhịp cuối",
                    notationTokens: "81+45:1 83+52:0.5 85:0.5 88+38:1.5 85+45:0.5 83+40:1 80+47:1 81,85,88+45:3"
                )
            ]
        ),

        // 5. 他不值得你心碎 (Anh Ấy Không Đáng Để Em Đau Lòng) — F# Major (6 sharps), 65 BPM, 9 pages
        PianoSheetScore(
            id: "SHEET_NOT_WORTH_HEARTBREAK",
            vietnameseTitle: "Không Đáng Để Đau Lòng (他不值得你心碎)",
            originalTitle: "陈墨一 — 他不值得你心碎",
            composerAndArtist: "Trần Mặc Nhất • Tiểu Thất",
            keyAndMeter: "Fa# trưởng (6 dấu #) • 65 BPM",
            nativeTempoBpm: 65,
            pagePrefix: "not_worth",
            pageCount: 9,
            overview: "Bản ballad giàu nội lực trên các phím đen giọng Fa# trưởng — rất tuyệt để luyện cảm giác phím đen trên P-45B.",
            segments: [
                PianoSheetLessonSegment(
                    id: "NW_S1", title: "Bài 5.1 — Mở đầu chậm trên phím đen", pageRangeLabel: "Trang 1 (Ô 1–7)",
                    startPage: 1, endPage: 1, practiceBpm: 58,
                    guideTip: "Đặt tự nhiên các ngón dài (2-3-4) lên cụm 3 phím đen F# – G# – A# và cụm 2 phím đen C# – D#",
                    notationTokens: "78:0.5 77:0.5 75:0.5 77:0.5 73,78+42:1.5 75+49:0.5 77+44:1.5 73:0.5 75+46:1 73+51:1 70+39:1.5 73:0.5 71+47:1 73+49:1 66+42:2"
                ),
                PianoSheetLessonSegment(
                    id: "NW_S2", title: "Bài 5.2 — Đoạn tự sự trầm lắng", pageRangeLabel: "Trang 2–4 (Ô 8–24)",
                    startPage: 2, endPage: 4, practiceBpm: 62,
                    guideTip: "Giữ nhịp 4/4 thật điềm tĩnh, chú ý nút nối (tie) ngân qua vạch nhịp",
                    notationTokens: "66+42:1 68+49:0.5 70:0.5 70+44:1.5 68:0.5 66+47:1 70+54:0.5 73:0.5 71+49:2 70+46:1 73+53:0.5 75:0.5 73+39:1.5 70:0.5 68+47:1 70+49:1 66+42:2"
                ),
                PianoSheetLessonSegment(
                    id: "NW_S3", title: "Bài 5.3 — Điệp khúc dâng trào", pageRangeLabel: "Trang 5–7 (Ô 25–43)",
                    startPage: 5, endPage: 7, practiceBpm: 65,
                    guideTip: "Hợp âm tay phải đầy đặn kết hợp bass trầm F#2 – D#2 – B1 – C#2 vang dày",
                    notationTokens: "73,78+42:1 77+49:0.5 78:0.5 80+44:1 78+51:0.5 77:0.5 75,78+39:1.5 73+46:0.5 71+35:1 75+42:0.5 78:0.5 77+37:1.5 75+44:0.5 73,78+42:2.5"
                ),
                PianoSheetLessonSegment(
                    id: "NW_S4", title: "Bài 5.4 — Khúc kết lắng đọng", pageRangeLabel: "Trang 8–9 (Ô 44–52)",
                    startPage: 8, endPage: 9, practiceBpm: 60,
                    guideTip: "Thả nhẹ lực phím ở 4 ô nhịp cuối, để hợp âm Fa# trưởng tan dần trong không gian",
                    notationTokens: "78+47:1 75+49:1 73+46:1 70+39:1 71+35:1 68+37:1 66,70,73+42:3.5"
                )
            ]
        )
    ]
}
