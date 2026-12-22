import Foundation

enum PianoAudioOutputMode: String, CaseIterable, Identifiable {
    case hardwarePianoOnly = "hardware"
    case ipadOrBluetooth = "ipad_bt"
    case silentPractice = "silent"

    var id: String { rawValue }
    var shortTitle: String {
        switch self {
        case .hardwarePianoOnly: return "Âm thanh Đàn"
        case .ipadOrBluetooth: return "iPad / Bluetooth"
        case .silentPractice: return "Im lặng"
        }
    }
}

enum PitchHelper {
    private static let latinNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    private static let solfegeNames = ["Đô", "Đô#", "Rê", "Rê#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si"]
    private static let blackSemitones: Set<Int> = [1, 3, 6, 8, 10]

    static func isBlackKey(_ note: UInt8) -> Bool {
        blackSemitones.contains(Int(note) % 12)
    }

    static func latin(_ note: UInt8) -> String {
        let idx = Int(note) % 12
        let oct = Int(note) / 12 - 1
        return "\(latinNames[idx])\(oct)"
    }

    static func solfege(_ note: UInt8) -> String {
        let idx = Int(note) % 12
        let oct = Int(note) / 12 - 1
        return "\(solfegeNames[idx])\(oct)"
    }

    static func bilingual(_ note: UInt8) -> String {
        "\(latin(note)) (\(solfege(note)))"
    }
}

struct SongStep: Codable, Hashable {
    let rightHand: [UInt8]
    let leftHand: [UInt8]
    let beats: Double
    let hint: String?

    init(rh: [UInt8], lh: [UInt8] = [], beats: Double = 1.0, hint: String? = nil) {
        self.rightHand = rh
        self.leftHand = lh
        self.beats = beats
        self.hint = hint
    }

    var allNotes: [UInt8] { leftHand + rightHand }
}

enum PianoSongTier: String, CaseIterable, Identifiable, Codable {
    case starter = "Nhập môn dễ chơi"
    case familiar = "Giai điệu quen thuộc"
    case twoHands = "Hai tay cảm xúc"
    case drill = "Luyện ngón nền tảng"

    var id: String { rawValue }
}

struct PianoExerciseSpec: Identifiable, Hashable {
    let id: String
    let title: String
    let composer: String
    let tier: PianoSongTier
    let defaultBpm: Int
    let scoreTiming: Bool
    let steps: [SongStep]
    let displayGuide: String

    var expectedChords: [[UInt8]] {
        steps.map(\.allNotes).filter { !$0.isEmpty }
    }

    static let drills: [PianoExerciseSpec] = [
        PianoExerciseSpec(
            id: "FIVE_WHITE", title: "Năm phím trắng C4–G4", composer: "Kỹ thuật cơ bản", tier: .drill,
            defaultBpm: 68, scoreTiming: true,
            steps: [60, 62, 64, 65, 67, 65, 64, 62, 60].map { SongStep(rh: [$0]) },
            displayGuide: "Tay phải số ngón 1-2-3-4-5 • C4 D4 E4 F4 G4"),
        PianoExerciseSpec(
            id: "BASS_RESONANCE", title: "Thử âm trầm 2 tay A1–C4", composer: "Kiểm âm Bass P-45B", tier: .drill,
            defaultBpm: 64, scoreTiming: false,
            steps: [
                SongStep(rh: [60], lh: [33], beats: 1.5, hint: "La trầm A1 + Đô4"),
                SongStep(rh: [64], lh: [36], beats: 1.5, hint: "Đô trầm C2 + Mi4"),
                SongStep(rh: [67], lh: [41], beats: 1.5, hint: "Fa trầm F2 + Sol4"),
                SongStep(rh: [72], lh: [43], beats: 2.0, hint: "Sol trầm G2 + Đô5")
            ],
            displayGuide: "Kiểm tra độ dày dải trầm A1–G2 kết hợp giai điệu tay phải"),
        PianoExerciseSpec(
            id: "HOLD_BEAT", title: "Giữ phách hai tay C3 + E4–G4", composer: "Độc lập hai tay", tier: .drill,
            defaultBpm: 64, scoreTiming: true,
            steps: [
                SongStep(rh: [64], lh: [48]), SongStep(rh: [67]), SongStep(rh: [64]), SongStep(rh: [67]),
                SongStep(rh: [64], lh: [48]), SongStep(rh: [67]), SongStep(rh: [64]), SongStep(rh: [67])
            ],
            displayGuide: "Tay trái C3 giữ phách mạnh, tay phải luân phiên Mi4 – Sol4"),
        PianoExerciseSpec(
            id: "CHORD_SWITCH", title: "Vòng hợp âm C – Am – F – G", composer: "Hòa âm đệm hát", tier: .drill,
            defaultBpm: 58, scoreTiming: true,
            steps: [
                SongStep(rh: [60, 64, 67], lh: [36], beats: 2.0, hint: "Đô trưởng (C)"),
                SongStep(rh: [57, 60, 64], lh: [33], beats: 2.0, hint: "La thứ (Am)"),
                SongStep(rh: [53, 57, 60], lh: [41], beats: 2.0, hint: "Fa trưởng (F)"),
                SongStep(rh: [55, 59, 62], lh: [43], beats: 2.0, hint: "Sol trưởng (G)")
            ],
            displayGuide: "Vòng hòa thanh 4 hợp âm nền tảng cho hàng trăm bài Pop/Ballad")
    ]

    static var catalog: [PianoExerciseSpec] {
        PianoSongCatalog.featuredSongs + drills
    }

    static func fromLesson(id: String, title: String, tag: String) -> PianoExerciseSpec {
        let notes = parseNoteTokens(tag)
        let steps = (notes.isEmpty ? [UInt8(60), 62, 64] : notes).map { SongStep(rh: [$0]) }
        return PianoExerciseSpec(
            id: id, title: title, composer: "Giáo trình 60 bài", tier: .drill,
            defaultBpm: 64, scoreTiming: steps.count > 1, steps: steps,
            displayGuide: "Nốt mục tiêu: \(tag)")
    }

    private static func parseNoteTokens(_ raw: String) -> [UInt8] {
        let map: [String: Int] = ["C":0,"C#":1,"DB":1,"D":2,"D#":3,"EB":3,"E":4,"F":5,"F#":6,"GB":6,"G":7,"G#":8,"AB":8,"A":9,"A#":10,"BB":10,"B":11]
        return raw.uppercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "#" }).compactMap { tok in
            let chars = Array(tok)
            guard chars.count >= 2, let oct = Int(String(chars.last!)),
                  let semi = map[String(chars.dropLast())] else { return nil }
            let midi = (oct + 1) * 12 + semi
            return (0..<128).contains(midi) ? UInt8(midi) : nil
        }
    }
}

struct RecordedNoteEvent: Codable, Equatable {
    let note: UInt8
    let velocity: UInt8
    let offsetMs: Int
    let durationMs: Int
}

struct PianoTakeRecord: Codable, Identifiable, Equatable {
    let id: String
    let exerciseId: String
    let title: String
    let lessonVersion: Int
    let bpm: Int
    let recordedAtUtc: String
    let freePlay: Bool
    let interrupted: Bool
    let loopAttempt: Int
    let events: [RecordedNoteEvent]
    let expectedChords: [[UInt8]]
    let matchedCount: Int
    let missingNotes: [UInt8]
    let extraNotes: [UInt8]
    let onBeatCount: Int?

    var denominator: Int { matchedCount + missingNotes.count + extraNotes.count }

    func makeShareReport(userQuestion: String) -> String {
        let cleanQ = userQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let prompt = cleanQ.isEmpty ? "Cún giúp anh chỉ ra hai điểm cần sửa và bài tập 5 phút nhé." : cleanQ
        if freePlay || expectedChords.isEmpty {
            return "\(title)\nChế độ: Chơi tự do • \(bpm) BPM • \(events.count) nốt đã ghi\(interrupted ? " (Ngắt cáp giữa chừng)" : "")\nCâu hỏi: \(prompt)"
        }
        let timingLine = onBeatCount.map { " • Đúng nhịp \($0)/\(max(1, matchedCount))" } ?? ""
        return "\(title) (v\(lessonVersion))\nTốc độ: \(bpm) BPM • Khớp \(matchedCount)/\(max(1, denominator))\(timingLine)\nThiếu: \(missingNotes.map(PitchHelper.latin).joined(separator: " ")) • Thừa: \(extraNotes.map(PitchHelper.latin).joined(separator: " "))\nCâu hỏi: \(prompt)"
    }
}
