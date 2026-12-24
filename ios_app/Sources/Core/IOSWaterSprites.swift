import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct ImprovDroplet { var x: CGFloat; var y: CGFloat; var vx: CGFloat; var vy: CGFloat; var r: CGFloat; var life: Double; var maxLife: Double; var isBubble: Bool }
struct ImprovCapsule { let note: UInt8; let isRightHand: Bool; var bottomY: CGFloat; var topY: CGFloat; var alpha: Double; var growing: Bool }
struct ImprovSplash { let x: CGFloat; var age: Double; let maxAge: Double; let scale: CGFloat }

/// Loads and caches refined silky water VFX sprites from Resources/Water/*.png for 60fps Canvas compositing.
enum IOSWaterSprites {
    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    static func image(_ name: String) -> UIImage? {
        let key = name as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        guard let url = MusicXmlScoreParser.resolveBundleUrl(
            name: base, ext: ext.isEmpty ? "png" : ext, subdirs: ["Water", nil]
        ), let img = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        cache.setObject(img, forKey: key)
        return img
    }
    #endif
}
