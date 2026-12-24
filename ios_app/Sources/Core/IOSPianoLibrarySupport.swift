import Foundation
#if canImport(UIKit)
import UIKit
#endif

enum IOSPianoSortMode: String, CaseIterable, Identifiable {
    case titleAsc = "Tên bài A–Z"
    case titleDesc = "Tên bài Z–A"
    case composer = "Tên tác giả"
    case measuresAsc = "Số ô nhịp tăng dần"
    case measuresDesc = "Số ô nhịp giảm dần"
    case newest = "Mới thêm gần đây"
    case recent = "Mở gần đây"
    var id: String { rawValue }
}

@MainActor
final class IOSPianoLibraryStateStore: ObservableObject {
    static let shared = IOSPianoLibraryStateStore()
    private static let favKey = "vd2.piano.favoriteIds"
    private static let openKey = "vd2.piano.lastOpenedAt"

    @Published private(set) var favoriteIds: Set<String>
    @Published private(set) var lastOpenedAt: [String: Double]

    private init() {
        let arr = UserDefaults.standard.stringArray(forKey: Self.favKey) ?? []
        favoriteIds = Set(arr)
        lastOpenedAt = (UserDefaults.standard.dictionary(forKey: Self.openKey) as? [String: Double]) ?? [:]
    }

    func isFavorite(_ id: String) -> Bool { favoriteIds.contains(id) }

    @discardableResult
    func toggleFavorite(_ id: String) -> Bool {
        let nowFav: Bool
        if favoriteIds.contains(id) { favoriteIds.remove(id); nowFav = false }
        else { favoriteIds.insert(id); nowFav = true }
        UserDefaults.standard.set(Array(favoriteIds), forKey: Self.favKey)
        return nowFav
    }

    func recordOpened(_ id: String) {
        lastOpenedAt[id] = Date().timeIntervalSince1970
        UserDefaults.standard.set(lastOpenedAt, forKey: Self.openKey)
    }
}

enum IOSPianoLibrarySearch {
    /// Normalizes Vietnamese diacritics + đ/d while keeping CJK characters untouched.
    static func normalize(_ raw: String) -> String {
        let collapsed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let folded = collapsed.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
        return folded.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "d").lowercased()
    }

    static func matches(entry: IOSPianoLibraryEntry, query: String) -> Bool {
        let q = normalize(query)
        if q.isEmpty { return true }
        let rawBag = [
            entry.vietnameseTitle, entry.originalTitle, entry.traditionalTitle,
            entry.pinyin, entry.composer, entry.performer, entry.keyLabel
        ].joined(separator: " ")
        return normalize(rawBag).contains(q)
    }

    @MainActor
    static func filterAndSort(
        entries: [IOSPianoLibraryEntry], query: String, favoritesOnly: Bool,
        sort: IOSPianoSortMode, state: IOSPianoLibraryStateStore
    ) -> [IOSPianoLibraryEntry] {
        let filtered = entries.filter { (!favoritesOnly || state.isFavorite($0.id)) && matches(entry: $0, query: query) }
        switch sort {
        case .titleAsc: return filtered.sorted { normalize($0.vietnameseTitle) < normalize($1.vietnameseTitle) }
        case .titleDesc: return filtered.sorted { normalize($0.vietnameseTitle) > normalize($1.vietnameseTitle) }
        case .composer: return filtered.sorted { normalize($0.composer) < normalize($1.composer) }
        case .measuresAsc: return filtered.sorted { $0.effectiveMeasures < $1.effectiveMeasures }
        case .measuresDesc: return filtered.sorted { $0.effectiveMeasures > $1.effectiveMeasures }
        case .newest: return filtered.sorted { $0.addedOrder > $1.addedOrder }
        case .recent: return filtered.sorted { (state.lastOpenedAt[$0.id] ?? 0) > (state.lastOpenedAt[$1.id] ?? 0) }
        }
    }
}

enum IOSPianoCoverLoader {
    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    static func image(named fileName: String, slug: String) -> UIImage? {
        let key = "\(fileName)|\(slug)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let candidates = [fileName, "\(slug).png", "default_cover.png"].filter { !$0.isEmpty }
        for cand in candidates {
            let base = (cand as NSString).deletingPathExtension
            let ext = (cand as NSString).pathExtension
            if let url = MusicXmlScoreParser.resolveBundleUrl(name: base, ext: ext.isEmpty ? "png" : ext, subdirs: ["Covers", nil]),
               let img = UIImage(contentsOfFile: url.path) {
                cache.setObject(img, forKey: key)
                return img
            }
        }
        return nil
    }
    #endif
}

struct IOSChordHudInfo {
    let keyLabel: String
    let chordSymbol: String
    let roman: String
}

enum IOSChordHarmonyAnalyzer {
    private static let sharpNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    private static let viKeys = ["Đô (C)", "Đô# (C#)", "Rê (D)", "Mi♭ (Eb)", "Mi (E)", "Fa (F)", "Fa# (F#)", "Sol (G)", "La♭ (Ab)", "La (A)", "Si♭ (Bb)", "Si (B)"]
    private static let majorProfile: [Double] = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    private static let minorProfile: [Double] = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]
    private static let templates: [(String, [Int])] = [("", [0, 4, 7]), ("m", [0, 3, 7]), ("7", [0, 4, 7, 10]), ("maj7", [0, 4, 7, 11]), ("m7", [0, 3, 7, 10])]
    private static let majRom = ["I", "bII", "II", "bIII", "III", "IV", "#IV", "V", "bVI", "VI", "bVII", "VII"]

    static func hudAt(score: CompiledPianoScore, sec: Double, transpose: Int) -> IOSChordHudInfo? {
        guard !score.events.isEmpty else { return nil }
        var global = Array(repeating: 0.0, count: 12)
        for e in score.events { global[mod12(Int(e.midiNote) + transpose)] += max(0.25, e.durationBeats) * (e.isRightHand ? 0.8 : 1.3) }
        var bestPc = 0; var isMin = false; var best = -Double.infinity
        for pc in 0..<12 {
            var mj = 0.0; var mn = 0.0
            for i in 0..<12 { mj += global[mod12(pc + i)] * majorProfile[i]; mn += global[mod12(pc + i)] * minorProfile[i] }
            if mj > best { best = mj; bestPc = pc; isMin = false }
            if mn > best { best = mn; bestPc = pc; isMin = true }
        }
        let keyLabel = "\(viKeys[bestPc]) \(isMin ? "thứ" : "trưởng")"
        let window = score.events.filter { sec >= $0.startSec - 0.15 && sec <= ($0.startSec + max(0.4, $0.durationSec) + 0.15) }
        guard !window.isEmpty else { return IOSChordHudInfo(keyLabel: keyLabel, chordSymbol: sharpNames[bestPc], roman: isMin ? "i" : "I") }
        var local = Array(repeating: 0.0, count: 12); var total = 0.0
        for e in window { let w = e.isRightHand ? 0.9 : 1.6; local[mod12(Int(e.midiNote) + transpose)] += w; total += w }
        var bestRoot = bestPc; var bestSuf = ""; var cBest = -Double.infinity
        for r in 0..<12 {
            for (suf, ivs) in templates {
                let inside = ivs.reduce(0.0) { $0 + local[mod12(r + $1)] }
                let s = inside - (total - inside) * 0.65
                if s > cBest { cBest = s; bestRoot = r; bestSuf = suf }
            }
        }
        let deg = mod12(bestRoot - bestPc)
        let rom = bestSuf.hasPrefix("m") && !bestSuf.hasPrefix("maj") ? majRom[deg].lowercased() : majRom[deg]
        return IOSChordHudInfo(keyLabel: keyLabel, chordSymbol: "\(sharpNames[bestRoot])\(bestSuf)", roman: rom)
    }

    private static func mod12(_ x: Int) -> Int { let r = x % 12; return r < 0 ? r + 12 : r }
}
