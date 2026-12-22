import Foundation

struct PianoExerciseSpec: Identifiable, Hashable {
    let id: String
    let title: String
    let defaultBpm: Int
    let scoreTiming: Bool
    let expectedChords: [[UInt8]]
    let displayGuide: String

    static let catalog: [PianoExerciseSpec] = [
        PianoExerciseSpec(id: "FIVE_WHITE", title: "Năm phím trắng C4–G4", defaultBpm: 60, scoreTiming: true,
                          expectedChords: [[60],[62],[64],[65],[67],[65],[64],[62],[60]],
                          displayGuide: "60 BPM • C4 D4 E4 F4 G4 F4 E4 D4 C4"),
        PianoExerciseSpec(id: "MIDDLE_C", title: "Định vị Đô trung (C4)", defaultBpm: 60, scoreTiming: false,
                          expectedChords: [[60]],
                          displayGuide: "Nhận diện đúng nốt C4 (MIDI 60) • Không trừ điểm nhịp"),
        PianoExerciseSpec(id: "HOLD_BEAT", title: "Giữ phách hai tay", defaultBpm: 60, scoreTiming: true,
                          expectedChords: [[48,64],[67],[64],[67],[48,64],[67],[64],[67]],
                          displayGuide: "60 BPM • Tay trái C3 ngân 4 phách, tay phải E4 G4"),
        PianoExerciseSpec(id: "CHORD_SWITCH", title: "Vòng hợp âm C – Am – F – G", defaultBpm: 56, scoreTiming: true,
                          expectedChords: [[60,64,67],[57,60,64],[53,57,60],[55,59,62]],
                          displayGuide: "56 BPM • C – Am – F – G (4 phách mỗi hợp âm)")
    ]

    static func fromLesson(id: String, title: String, tag: String) -> PianoExerciseSpec {
        let notes = parseNoteTokens(tag)
        let chords = notes.isEmpty ? [[UInt8(60)], [UInt8(62)], [UInt8(64)]] : notes.map { [$0] }
        return PianoExerciseSpec(id: id, title: title, defaultBpm: 60, scoreTiming: chords.count > 1,
                                 expectedChords: chords, displayGuide: "Nốt mục tiêu: \(tag)")
    }

    private static func parseNoteTokens(_ raw: String) -> [UInt8] {
        let map: [String: Int] = ["C":0,"C#":1,"DB":1,"D":2,"D#":3,"EB":3,"E":4,"F":5,"F#":6,"GB":6,"G":7,"G#":8,"AB":8,"A":9,"A#":10,"BB":10,"B":11]
        return raw.uppercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "#" }).compactMap { tok in
            let chars = Array(tok)
            guard chars.count >= 2, let oct = Int(String(chars.last!)) else { return nil }
            guard let semi = map[String(chars.dropLast())] else { return nil }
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
        return "\(title) (v\(lessonVersion))\nTốc độ: \(bpm) BPM • Khớp \(matchedCount)/\(max(1, denominator))\(timingLine)\nThiếu: \(missingNotes.map(String.init).joined(separator: " ")) • Thừa: \(extraNotes.map(String.init).joined(separator: " "))\nCâu hỏi: \(prompt)"
    }
}

enum PianoToneSynth {
    static func buildWarmPianoWav(frequency: Double, duration: Double = 0.42) -> Data {
        let rate = 22050
        let count = Int(Double(rate) * duration)
        var pcm = Data(capacity: count * 2)
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let env = exp(-5.5 * t) * min(1.0, t * 120.0)
            let sample = env * (0.72 * sin(2 * .pi * frequency * t) + 0.20 * sin(4 * .pi * frequency * t) + 0.08 * sin(6 * .pi * frequency * t))
            var s16 = Int16(max(-32767.0, min(32767.0, sample * 22000.0))).littleEndian
            withUnsafeBytes(of: &s16) { pcm.append(contentsOf: $0) }
        }
        var wav = Data("RIFF".utf8)
        func appendU32(_ v: UInt32) { var le = v.littleEndian; withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) } }
        func appendU16(_ v: UInt16) { var le = v.littleEndian; withUnsafeBytes(of: &le) { wav.append(contentsOf: $0) } }
        appendU32(UInt32(36 + pcm.count)); wav.append(contentsOf: "WAVEfmt ".utf8)
        appendU32(16); appendU16(1); appendU16(1); appendU32(UInt32(rate)); appendU32(UInt32(rate * 2)); appendU16(2); appendU16(16)
        wav.append(contentsOf: "data".utf8); appendU32(UInt32(pcm.count)); wav.append(pcm)
        return wav
    }
}
