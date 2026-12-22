import Foundation

/// Curated repertoire of 12 famous, melodic pieces arranged progressively for Yamaha P-45B & iPad.
enum PianoSongCatalog {
    private static func melody(_ pairs: [(UInt8, Double)]) -> [SongStep] {
        pairs.map { SongStep(rh: [$0.0], beats: $0.1) }
    }

    private static func duet(_ tuples: [(UInt8, UInt8?, Double)]) -> [SongStep] {
        tuples.map { SongStep(rh: [$0.0], lh: $0.1.map { [$0] } ?? [], beats: $0.2) }
    }

    static let featuredSongs: [PianoExerciseSpec] = [
        // TIER 1: NHẬP MÔN DỄ CHƠI
        PianoExerciseSpec(
            id: "SONG_ODE_TO_JOY", title: "Ode to Joy (Giao hưởng số 9)", composer: "L. v. Beethoven",
            tier: .starter, defaultBpm: 104, scoreTiming: true,
            steps: melody([
                (64,1),(64,1),(65,1),(67,1), (67,1),(65,1),(64,1),(62,1),
                (60,1),(60,1),(62,1),(64,1), (64,1.5),(62,0.5),(62,2.0),
                (64,1),(64,1),(65,1),(67,1), (67,1),(65,1),(64,1),(62,1),
                (60,1),(60,1),(62,1),(64,1), (62,1.5),(60,0.5),(60,2.0)
            ]),
            displayGuide: "Thế tay Đô trưởng C4–G4 (5 ngón cố định, không cần đổi thế tay)"
        ),
        PianoExerciseSpec(
            id: "SONG_TWINKLE", title: "Twinkle Twinkle Little Star", composer: "W. A. Mozart",
            tier: .starter, defaultBpm: 96, scoreTiming: true,
            steps: melody([
                (60,1),(60,1),(67,1),(67,1),(69,1),(69,1),(67,2),
                (65,1),(65,1),(64,1),(64,1),(62,1),(62,1),(60,2),
                (67,1),(67,1),(65,1),(65,1),(64,1),(64,1),(62,2),
                (60,1),(60,1),(67,1),(67,1),(69,1),(69,1),(67,2),
                (65,1),(65,1),(64,1),(64,1),(62,1),(62,1),(60,2)
            ]),
            displayGuide: "Luyện bước nhảy quãng 5 Đô4 -> Sol4 tròn tiếng, nhịp đều"
        ),
        PianoExerciseSpec(
            id: "SONG_JINGLE_BELLS", title: "Jingle Bells (Điệp khúc)", composer: "James Pierpont",
            tier: .starter, defaultBpm: 112, scoreTiming: true,
            steps: melody([
                (64,1),(64,1),(64,2), (64,1),(64,1),(64,2),
                (64,1),(67,1),(60,1.5),(62,0.5), (64,3),
                (65,1),(65,1),(65,1.5),(65,0.5), (65,1),(64,1),(64,1),(64,1),
                (64,1),(62,1),(62,1),(64,1), (62,2),(67,2)
            ]),
            displayGuide: "Giai điệu vui tươi C4–G4, luyện giữ trường độ nốt trắng & nốt chấm dôi"
        ),
        PianoExerciseSpec(
            id: "SONG_HAPPY_BIRTHDAY", title: "Happy Birthday to You", composer: "Mildred & Patty Hill",
            tier: .starter, defaultBpm: 96, scoreTiming: true,
            steps: melody([
                (67,0.75),(67,0.25),(69,1),(67,1),(72,1),(71,2),
                (67,0.75),(67,0.25),(69,1),(67,1),(74,1),(72,2),
                (67,0.75),(67,0.25),(79,1),(76,1),(72,1),(71,1),(69,2),
                (77,0.75),(77,0.25),(76,1),(72,1),(74,1),(72,2.5)
            ]),
            displayGuide: "Nhịp 3/4 thực tế; chú ý vươn ngón út lên Sol5 (G5) ở câu cao trào"
        ),

        // TIER 2: GIAI ĐIỆU QUEN THUỘC (CÓ CHẤM NỐT BASS ĐỆM NHẸ)
        PianoExerciseSpec(
            id: "SONG_FUR_ELISE", title: "Für Elise (Khúc dạo đầu)", composer: "L. v. Beethoven",
            tier: .familiar, defaultBpm: 108, scoreTiming: true,
            steps: duet([
                (76,nil,0.5),(75,nil,0.5),(76,nil,0.5),(75,nil,0.5),(76,nil,0.5),(71,nil,0.5),(74,nil,0.5),(72,nil,0.5),
                (69,45,1.0),(60,52,0.5),(64,57,0.5),(69,nil,0.5),(71,40,1.0),(64,52,0.5),(68,56,0.5),(71,nil,0.5),
                (72,45,1.5),(64,52,0.5),(76,nil,0.5),(75,nil,0.5),(76,nil,0.5),(75,nil,0.5),(76,nil,0.5),(71,nil,0.5),(74,nil,0.5),(72,nil,0.5),
                (69,45,1.0),(60,52,0.5),(64,57,0.5),(69,nil,0.5),(71,40,1.0),(64,56,0.5),(72,nil,0.5),(71,nil,0.5),(69,45,2.5)
            ]),
            displayGuide: "Bản nhạc quốc dân La thứ: Tay phải láy E5–D#5, tay trái điểm bass trầm A2 & E2"
        ),
        PianoExerciseSpec(
            id: "SONG_CANON_IN_D", title: "Canon in D (Chủ đề lãng mạn)", composer: "Johann Pachelbel",
            tier: .familiar, defaultBpm: 74, scoreTiming: true,
            steps: duet([
                (78,50,2),(76,45,2),(74,47,2),(73,42,2), (71,43,2),(69,38,2),(71,43,2),(73,45,2),
                (74,50,1),(78,nil,1),(81,45,1),(79,nil,1), (78,47,1),(74,nil,1),(78,42,1),(76,nil,1),
                (74,43,1),(71,nil,1),(74,38,1),(69,nil,1), (67,43,1),(71,nil,1),(69,45,1),(73,nil,1),(74,50,2.5)
            ]),
            displayGuide: "Vòng trầm kinh điển D3–A2–B2–F#2–G2–D2–G2–A2 quyện cùng giai điệu D5–A5"
        ),
        PianoExerciseSpec(
            id: "SONG_AULD_LANG_SYNE", title: "Auld Lang Syne (Khúc giao mùa)", composer: "Dân ca Scotland",
            tier: .familiar, defaultBpm: 86, scoreTiming: true,
            steps: duet([
                (60,nil,1), (65,41,1.5),(65,nil,0.5),(65,nil,1),(69,nil,1),
                (67,48,1.5),(65,nil,0.5),(67,nil,1),(69,nil,1),
                (65,41,1.5),(65,nil,0.5),(69,nil,1),(72,nil,1), (74,46,2.5),(74,nil,1),
                (72,41,1.5),(69,nil,0.5),(69,nil,1),(65,nil,1),
                (67,48,1.5),(65,nil,0.5),(67,nil,1),(69,nil,0.5),(67,nil,0.5),
                (65,38,1.5),(62,nil,0.5),(62,nil,1),(60,48,1), (65,41,3.0)
            ]),
            displayGuide: "Giai điệu ấm áp giọng Fa trưởng, dẫm nhẹ Pedal vang ở mỗi đầu ô nhịp"
        ),
        PianoExerciseSpec(
            id: "SONG_MINUET_G", title: "Minuet in G Major (BWV Anh. 114)", composer: "J. S. Bach / C. Petzold",
            tier: .familiar, defaultBpm: 104, scoreTiming: true,
            steps: duet([
                (74,43,1),(67,nil,0.5),(69,nil,0.5),(71,nil,0.5),(72,nil,0.5), (74,43,1),(67,nil,1),(67,nil,1),
                (76,48,1),(72,nil,0.5),(74,nil,0.5),(76,nil,0.5),(78,nil,0.5), (79,47,1),(67,nil,1),(67,nil,1),
                (72,45,1),(74,nil,0.5),(72,nil,0.5),(71,nil,0.5),(69,nil,0.5),
                (71,47,1),(72,nil,0.5),(71,nil,0.5),(69,nil,0.5),(67,nil,0.5),
                (66,50,1),(67,nil,0.5),(69,nil,0.5),(71,nil,0.5),(67,nil,0.5), (69,38,2.5)
            ]),
            displayGuide: "Nhịp 3/4 cổ điển thanh lịch, luyện đối đáp độc lập giữa hai bàn tay"
        ),

        // TIER 3: HAI TAY CẢM XÚC (KHAI THÁC TRỌN DẢI TRẦM P-45B)
        PianoExerciseSpec(
            id: "SONG_RIVER_FLOWS", title: "River Flows in You (Điệp khúc)", composer: "Yiruma",
            tier: .twoHands, defaultBpm: 72, scoreTiming: true,
            steps: duet([
                (69,42,0.5),(68,49,0.5),(69,54,0.5),(68,nil,0.5),(69,nil,0.5),(64,nil,0.5),(69,nil,0.5),(62,38,1.5),
                (61,45,0.5),(62,50,0.5),(64,nil,0.5),(69,45,0.5),(68,52,1.0),(64,40,1.5),
                (69,42,0.5),(73,49,0.5),(76,54,0.5),(73,nil,0.5),(71,38,0.5),(69,45,0.5),(68,50,0.5),(69,45,1.0),
                (71,40,0.5),(73,47,0.5),(74,nil,0.5),(76,nil,0.5),(73,45,1.0),(71,40,1.0),(69,42,2.5)
            ]),
            displayGuide: "Hòa âm F#m – D – A – E giàu chất tự sự; tay trái rải âm trầm F#2 – D2 – A2 – E2"
        ),
        PianoExerciseSpec(
            id: "SONG_MARIAGE_DAMOUR", title: "Mariage d'Amour (Dream Wedding)", composer: "Paul de Senneville",
            tier: .twoHands, defaultBpm: 84, scoreTiming: true,
            steps: duet([
                (67,43,1),(79,50,1),(77,55,0.5),(75,nil,0.5),(74,nil,1),(72,nil,0.5),(74,nil,1.5),
                (66,38,1),(78,45,1),(76,50,0.5),(74,nil,0.5),(72,nil,1),(70,nil,0.5),(72,nil,1.5),
                (67,39,1),(75,46,1),(74,51,0.5),(72,nil,0.5),(70,36,1),(69,43,0.5),(70,nil,1.0),(67,43,2.5)
            ]),
            displayGuide: "Giai điệu lãng mạn giọng Sol thứ với nốt trầm sâu G2 – D2 – Eb2 – C2"
        ),
        PianoExerciseSpec(
            id: "SONG_GREENSLEEVES", title: "Greensleeves (Dân ca cổ điển Anh)", composer: "Khuyết danh TK XVI",
            tier: .twoHands, defaultBpm: 94, scoreTiming: true,
            steps: duet([
                (69,nil,1), (72,45,2),(74,52,1), (76,43,1.5),(77,nil,0.5),(76,50,1),
                (74,41,2),(71,48,1), (67,40,1.5),(69,nil,0.5),(71,47,1),
                (72,45,2),(69,52,1), (69,41,1.5),(68,nil,0.5),(69,48,1),
                (71,40,2),(68,47,1), (64,40,2.5)
            ]),
            displayGuide: "Nhịp 3/4 du dương, kết hợp rải trầm La thứ – Sol trưởng – Fa trưởng – Mi trưởng"
        ),
        PianoExerciseSpec(
            id: "SONG_NOCTURNE_OP9", title: "Nocturne Op. 9 No. 2 (Chủ đề)", composer: "Frédéric Chopin",
            tier: .twoHands, defaultBpm: 62, scoreTiming: true,
            steps: duet([
                (67,nil,1), (75,39,2),(74,46,1), (75,39,1.5),(74,nil,0.5),(72,46,1),
                (74,46,2),(67,53,1), (72,39,2),(67,46,1),
                (77,36,2),(75,43,1), (74,43,1.5),(72,nil,0.5),(74,50,1), (75,48,3.0)
            ]),
            displayGuide: "Khúc dạ khúc trữ tình Mi giáng trưởng, đánh mềm cổ tay (legato) kèm Pedal vang"
        )
    ]
}
