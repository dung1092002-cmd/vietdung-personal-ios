import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct IOSSystemMeasure: Codable, Hashable {
    let n: Int
    let x: Double
    let w: Double
}

struct IOSSystemStrip: Codable, Identifiable, Hashable {
    let index: Int
    let file: String
    let width: Int
    let height: Int
    let measures: [IOSSystemMeasure]
    var id: Int { index }
}

private struct IOSSystemsManifestPayload: Codable {
    let prefix: String?
    let systemCount: Int?
    let systems: [IOSSystemStrip]
}

enum IOSSheetSystemsLoader {
    private static var cache: [String: [IOSSystemStrip]] = [:]

    static func loadSystems(prefix: String) -> [IOSSystemStrip] {
        if let hit = cache[prefix] { return hit }
        guard let url = MusicXmlScoreParser.resolveBundleUrl(
            name: "\(prefix).systems", ext: "json", subdirs: ["Scores/Engraved", "Alfred/Engraved", "Engraved", nil]
        ), let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(IOSSystemsManifestPayload.self, from: data) else {
            return []
        }
        cache[prefix] = decoded.systems
        return decoded.systems
    }

    static func buildScreenPages(systems: [IOSSystemStrip], availW: CGFloat, availH: CGFloat, gap: CGFloat) -> [[IOSSystemStrip]] {
        guard !systems.isEmpty, availW > 40, availH > 40 else { return [] }
        var pages: [[IOSSystemStrip]] = []
        var current: [IOSSystemStrip] = []
        var usedH: CGFloat = 0
        for sys in systems {
            let ratio = CGFloat(max(40, sys.height)) / CGFloat(max(100, sys.width))
            let h = availW * ratio
            let nextH = current.isEmpty ? h : usedH + gap + h
            if !current.isEmpty && nextH > availH {
                pages.append(current)
                current.removeAll(keepingCapacity: true)
                usedH = 0
            }
            current.append(sys)
            usedH = current.count == 1 ? h : usedH + gap + h
        }
        if !current.isEmpty { pages.append(current) }
        return pages
    }
}

enum IOSOrientationHelper {
    static var isPhone: Bool {
        #if canImport(UIKit)
        return UIDevice.current.userInterfaceIdiom == .phone
        #else
        return false
        #endif
    }

    static func requestLandscape() {
        #if canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        if #available(iOS 16.0, *) {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) { _ in }
        }
        #endif
    }

    static func requestAll() {
        #if canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        if #available(iOS 16.0, *) {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .all)) { _ in }
        }
        #endif
    }
}
