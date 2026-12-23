import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct PianoSheetLessonSegment: Identifiable, Hashable {
    let id: String
    let title: String
    let pageRangeLabel: String
    let startPage: Int
    let endPage: Int
    let practiceBpm: Int
    let guideTip: String
    let notationTokens: String

    func toExerciseSpec(scoreTitle: String, composer: String) -> PianoExerciseSpec {
        PianoExerciseSpec(
            id: id,
            title: "\(scoreTitle) • \(title)",
            composer: composer,
            tier: .twoHands,
            defaultBpm: practiceBpm,
            scoreTiming: true,
            steps: PianoSheetLibrary.parseRichSteps(notationTokens),
            displayGuide: "\(pageRangeLabel) • \(guideTip)"
        )
    }
}

struct PianoSheetScore: Identifiable, Hashable {
    let id: String
    let vietnameseTitle: String
    let originalTitle: String
    let composerAndArtist: String
    let keyAndMeter: String
    let nativeTempoBpm: Int
    let pagePrefix: String
    let pageCount: Int
    let overview: String
    let segments: [PianoSheetLessonSegment]

    var pageFilenames: [String] {
        (1...max(1, pageCount)).map { String(format: "%@_p%02d", pagePrefix, $0) }
    }

    func fullScoreExercise() -> PianoExerciseSpec {
        let combined = segments.map(\.notationTokens).joined(separator: " ")
        return PianoExerciseSpec(
            id: "\(id)_FULL",
            title: "\(vietnameseTitle) (Trọn bài)",
            composer: composerAndArtist,
            tier: .twoHands,
            defaultBpm: nativeTempoBpm,
            scoreTiming: true,
            steps: PianoSheetLibrary.parseRichSteps(combined),
            displayGuide: "\(keyAndMeter) • Ghép liền mạch \(segments.count) phần"
        )
    }
}

enum PianoSheetLibrary {
    static var allScores: [PianoSheetScore] { PianoSheetNotationData.scores }

    /// Parses rich multi-note two-hand tokens: `RH1,RH2+LH1,LH2:beats` (e.g. `64,68+40,47:1.5` or `76+45:1` or `-+42:0.5`).
    static func parseRichSteps(_ notation: String) -> [SongStep] {
        var steps: [SongStep] = []
        for raw in notation.split(whereSeparator: \.isWhitespace) {
            let parts = raw.split(separator: ":")
            guard let pitchSpec = parts.first else { continue }
            let beats = parts.count > 1 ? max(0.2, Double(parts[1]) ?? 1.0) : 1.0
            let handParts = pitchSpec.split(separator: "+", omittingEmptySubsequences: false)
            let rh = handParts.indices.contains(0) ? parseChord(handParts[0]) : []
            let lh = handParts.indices.contains(1) ? parseChord(handParts[1]) : []
            if !rh.isEmpty || !lh.isEmpty {
                steps.append(SongStep(rh: rh, lh: lh, beats: beats))
            }
        }
        return steps
    }

    private static func parseChord(_ sub: Substring) -> [UInt8] {
        guard sub != "-" else { return [] }
        return sub.split(separator: ",").compactMap { tok in
            guard let v = UInt8(tok), (21...108).contains(v) else { return nil }
            return v
        }
    }

    #if canImport(UIKit)
    static func loadPageImage(baseName: String) -> UIImage? {
        if let url = Bundle.main.url(forResource: baseName, withExtension: "jpg", subdirectory: "SheetPages"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        if let url = Bundle.main.url(forResource: baseName, withExtension: "jpg"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return nil
    }
    #endif
}
