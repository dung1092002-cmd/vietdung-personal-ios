import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct IOSAlfredTheoryBlock: Codable, Hashable {
    let headingVi: String
    let bodyVi: String
    let rememberVi: String?
    let illustrationPlate: String?
    let illustrationCaptionVi: String?
}

struct IOSAlfredDiagramSpec: Codable, Hashable {
    let type: String
    let captionVi: String?
    let param: String?
    let rhNotes: [Int]?
    let rhFingers: [Int]?
    let lhNotes: [Int]?
    let lhFingers: [Int]?
}

struct IOSAlfredPieceSpec: Codable, Hashable, Identifiable {
    let slug: String
    let titleVi: String
    let originalTitle: String?
    let bpm: Int
    let timeSig: String
    let keyVi: String
    let guideVi: String?
    let lyricMeaningVi: String?
    let practiceMidi: [Int]?
    var id: String { slug }
}

struct IOSAlfredQuizItem: Codable, Hashable, Identifiable {
    let id: String
    let questionVi: String
    let options: [String]
    let answerIndex: Int
    let explanationVi: String?
    let targetMidi: Int?
}

struct IOSAlfredActivitySpec: Codable, Hashable {
    let section: String
    let requiresKeyboard: Bool
}

struct IOSAlfredLesson: Codable, Hashable, Identifiable {
    let id: String
    let kind: String
    let pageLabel: String
    let rawPages: [String]?
    let titleVi: String
    let subtitleEn: String?
    let goalVi: String
    let theoryBlocks: [IOSAlfredTheoryBlock]
    let diagrams: [IOSAlfredDiagramSpec]?
    let pieces: [IOSAlfredPieceSpec]?
    let quizzes: [IOSAlfredQuizItem]?
    let lessonNumber: Int?
    let lessonMode: String?
    let requiresKeyboard: Bool?
    let activities: [IOSAlfredActivitySpec]?
    let illustrationPlate: String?
    let illustrationAltVi: String?

    var lessonTag: String {
        if let n = lessonNumber, n > 0 { return String(format: "Bài %02d", n) }
        return "Bài học"
    }

    var hasPlayableActivity: Bool {
        guard let pcs = pieces, !pcs.isEmpty else { return false }
        return pcs.contains { !$0.slug.isEmpty || !(($0.practiceMidi ?? []).isEmpty) }
    }

    var hasPairedBlockPlates: Bool {
        theoryBlocks.contains { !($0.illustrationPlate ?? "").isEmpty }
    }

    var isKeyboardMapLesson: Bool {
        guard let dgs = diagrams, let first = dgs.first else { return false }
        return first.type == "KeyboardBlackGroups" && theoryBlocks.count >= 2 && !hasPairedBlockPlates
    }

    func sectionRequiresKeyboard(_ sectionKey: String) -> Bool {
        if let hit = activities?.first(where: { $0.section.caseInsensitiveCompare(sectionKey) == .orderedSame }) {
            return hit.requiresKeyboard
        }
        return sectionKey == "practice_piece" && hasPlayableActivity
    }
}

struct IOSAlfredUnit: Codable, Hashable, Identifiable {
    let id: String
    let unitNumber: Int
    let titleVi: String
    let pageRange: String
    let lessons: [IOSAlfredLesson]
}

struct IOSAlfredBook: Codable, Hashable, Identifiable {
    let bookNumber: Int
    let titleVi: String
    let originalTitle: String
    let authors: String
    let totalPages: Int
    let units: [IOSAlfredUnit]
    var id: Int { bookNumber }
}

struct IOSAlfredCurriculumDoc: Codable {
    let schemaVersion: Int
    let books: [IOSAlfredBook]
}

enum IOSAlfredCatalog {
    private static var cachedDoc: IOSAlfredCurriculumDoc?
    private static var scoreCache: [String: CompiledPianoScore] = [:]
    #if canImport(UIKit)
    private static let imgCache = NSCache<NSString, UIImage>()
    #endif

    static func load() -> IOSAlfredCurriculumDoc {
        if let hit = cachedDoc { return hit }
        if let url = MusicXmlScoreParser.resolveBundleUrl(name: "curriculum", ext: "json", subdirs: ["Alfred", nil]),
           let data = try? Data(contentsOf: url),
           let doc = try? JSONDecoder().decode(IOSAlfredCurriculumDoc.self, from: data) {
            cachedDoc = doc
            return doc
        }
        let empty = IOSAlfredCurriculumDoc(schemaVersion: 1, books: [])
        cachedDoc = empty
        return empty
    }

    static func allLessons() -> [(book: IOSAlfredBook, unit: IOSAlfredUnit, lesson: IOSAlfredLesson)] {
        var out: [(IOSAlfredBook, IOSAlfredUnit, IOSAlfredLesson)] = []
        for b in load().books {
            for u in b.units {
                for l in u.lessons { out.append((b, u, l)) }
            }
        }
        return out
    }

    static func findLesson(_ id: String?) -> (book: IOSAlfredBook, unit: IOSAlfredUnit, lesson: IOSAlfredLesson)? {
        let all = allLessons()
        guard !all.isEmpty else { return nil }
        if let id, !id.isEmpty {
            if let exact = all.first(where: { $0.lesson.id.caseInsensitiveCompare(id) == .orderedSame }) { return exact }
            if let pref = all.first(where: { $0.lesson.id.lowercased().hasPrefix(id.lowercased() + "_") }) { return pref }
        }
        return all[0]
    }

    static func resolveStripFileNames(slug: String) -> [String] {
        let sys = IOSSheetSystemsLoader.loadSystems(prefix: slug)
        if !sys.isEmpty { return sys.map(\.file) }
        var out: [String] = []
        for i in 1...16 {
            let name = String(format: "%@_s%02d", slug, i)
            if MusicXmlScoreParser.resolveBundleUrl(name: name, ext: "png", subdirs: ["Alfred/Engraved", "Engraved", nil]) != nil {
                out.append("\(name).png")
            } else if i > 1 { break }
        }
        return out
    }

    static func loadPieceScore(_ piece: IOSAlfredPieceSpec) -> CompiledPianoScore {
        if let hit = scoreCache[piece.slug] { return hit }
        let orig = piece.originalTitle ?? ""
        let fullTitle = orig.isEmpty ? piece.titleVi : "\(piece.titleVi) (\(orig))"
        let keyMeter = "\(piece.keyVi) • \(piece.timeSig) • \(piece.bpm) BPM"
        let strips = resolveStripFileNames(slug: piece.slug)

        if let url = MusicXmlScoreParser.resolveBundleUrl(name: piece.slug, ext: "musicxml", subdirs: ["Alfred/Scores", "Scores", nil]),
           let data = try? Data(contentsOf: url),
           let loaded = MusicXmlScoreParser.loadFromData(data, id: "ALFRED_\(piece.slug.uppercased())", title: fullTitle, composer: "Giáo trình Piano Alfred", keyAndMeter: keyMeter, pagePaths: strips) {
            scoreCache[piece.slug] = loaded
            return loaded
        }
        let notes = (piece.practiceMidi ?? [60]).compactMap { (0...127).contains($0) ? UInt8($0) : nil }
        let ex = PianoExerciseSpec(id: "ALFRED_\(piece.slug)", title: fullTitle, composer: "Giáo trình Piano Alfred", tier: .drill, defaultBpm: max(40, piece.bpm), scoreTiming: true, steps: (notes.isEmpty ? [UInt8(60)] : notes).map { SongStep(rh: [$0]) }, displayGuide: piece.guideVi ?? keyMeter)
        let fallback = MusicXmlScoreParser.fromSimpleExercise(ex)
        scoreCache[piece.slug] = fallback
        return fallback
    }

    static func toFullscreenEntry(_ piece: IOSAlfredPieceSpec) -> IOSPianoLibraryEntry {
        let sc = loadPieceScore(piece)
        let orig = piece.originalTitle ?? ""
        return IOSPianoLibraryEntry(
            id: "alfred_\(piece.slug)", shortNavName: piece.titleVi, vietnameseTitle: piece.titleVi,
            composer: "Giáo trình Piano Alfred", keyAndMeter: "\(piece.keyVi) • \(piece.timeSig) • \(piece.bpm) BPM",
            overview: piece.guideVi ?? "", pagePrefix: piece.slug, rawPageCount: max(1, sc.engravedPageNames.count),
            hasFullMusicXml: true, fullScore: sc, legacyScore: PianoSheetLibrary.allScores[0],
            originalTitle: orig, traditionalTitle: orig, keyLabel: piece.keyVi, meterLabel: piece.timeSig,
            bpm: piece.bpm, measureCount: sc.totalMeasures
        )
    }

    #if canImport(UIKit)
    static func loadPlateImage(_ baseName: String) -> UIImage? {
        let key = "plate_\(baseName)" as NSString
        if let hit = imgCache.object(forKey: key) { return hit }
        for ext in ["png", "webp", "jpg"] {
            if let u = MusicXmlScoreParser.resolveBundleUrl(name: baseName, ext: ext, subdirs: ["Alfred/Illustrations", "Illustrations", nil]),
               let img = UIImage(contentsOfFile: u.path) {
                imgCache.setObject(img, forKey: key)
                return img
            }
        }
        return nil
    }

    static func loadRawPageImage(_ fileName: String) -> UIImage? {
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        guard let u = MusicXmlScoreParser.resolveBundleUrl(name: base, ext: ext.isEmpty ? "jpg" : ext, subdirs: ["Alfred/RawPages", "RawPages", nil]) else { return nil }
        return UIImage(contentsOfFile: u.path)
    }
    #endif
}
