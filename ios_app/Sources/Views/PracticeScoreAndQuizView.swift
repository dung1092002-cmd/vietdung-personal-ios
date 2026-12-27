import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Shared piece practice card with full-width zoomable engraved score viewer (- 100% + Vừa khung Xem lớn).
struct PracticePieceCardView: View {
    let piece: IOSAlfredPieceSpec
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var player: ExpressiveScorePlayer
    let onPracticeOnVirtualPiano: (IOSAlfredPieceSpec) -> Void
    let onOpenWaterfall: (CompiledPianoScore) -> Void
    let onOpenFullscreenSheet: (IOSPianoLibraryEntry) -> Void

    @State private var zoom: CGFloat = 1.0

    var body: some View {
        let compiled = IOSAlfredCatalog.loadPieceScore(piece)
        let strips = IOSAlfredCatalog.resolveStripFileNames(slug: piece.slug)
        let playing = player.isPlaying && player.activeScoreId == compiled.id
        let orig = piece.originalTitle ?? ""
        let meta = orig.isEmpty
            ? "\(piece.keyVi)  ·  Nhịp \(piece.timeSig)  ·  \(piece.bpm) BPM"
            : "\(orig)   ·   \(piece.keyVi)  ·  Nhịp \(piece.timeSig)  ·  \(piece.bpm) BPM"

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(piece.titleVi)
                    .font(PracticeQuietTokens.font(size: 19, weight: .semibold))
                    .foregroundStyle(PracticeQuietTokens.headingInk)
                Text(meta)
                    .font(PracticeQuietTokens.font(size: 13.5))
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    pillBtn(playing ? "⏸ Dừng mẫu" : "♪ Nghe mẫu", bg: playing ? PracticeQuietTokens.activePillBg : PracticeQuietTokens.cardBg, fg: playing ? PracticeQuietTokens.activePillInk : PracticeQuietTokens.headingInk) {
                        player.togglePlay(compiled, engine: piano)
                    }
                    pillBtn("▶ Luyện trên Đàn ảo", bg: PracticeQuietTokens.subtleBg, fg: PracticeQuietTokens.headingInk) {
                        onPracticeOnVirtualPiano(piece)
                    }
                    pillBtn("✦ Thác nốt", bg: PracticeQuietTokens.gold, fg: PracticeQuietTokens.darkInkOnGold) {
                        player.stop()
                        onOpenWaterfall(compiled)
                    }
                    pillBtn("⛶ Toàn màn", bg: PracticeQuietTokens.cardBg, fg: PracticeQuietTokens.headingInk) {
                        onOpenFullscreenSheet(IOSAlfredCatalog.toFullscreenEntry(piece))
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .trailing)

            if let g = piece.guideVi, !g.isEmpty {
                Text("Hướng dẫn kỹ thuật: \(g)")
                    .font(PracticeQuietTokens.font(size: 15))
                    .foregroundStyle(PracticeQuietTokens.bodyInk)
                    .lineSpacing(4)
            }
            if let lyr = piece.lyricMeaningVi, !lyr.isEmpty {
                Text("Ý nghĩa lời bài hát: \(lyr)")
                    .font(PracticeQuietTokens.font(size: 14).italic())
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PracticeQuietTokens.creamBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if !strips.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(strips.count > 1 ? "Bản nhạc thực hành (\(strips.count) khuông)" : "Bản nhạc thực hành")
                            .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                            .foregroundStyle(PracticeQuietTokens.darkInkOnGold)
                        Spacer()
                        HStack(spacing: 6) {
                            smallZoomBtn("−") { zoom = max(0.75, (zoom - 0.25)) }
                            Text("\(Int((zoom * 100).rounded()))%")
                                .font(PracticeQuietTokens.font(size: 13, weight: .semibold))
                                .foregroundStyle(PracticeQuietTokens.darkInkOnGold)
                                .appllamaTabular()
                                .frame(minWidth: 42)
                            smallZoomBtn("+") { zoom = min(2.25, (zoom + 0.25)) }
                            smallZoomBtn("Vừa khung") { zoom = 1.0 }
                            smallZoomBtn("⛶ Xem lớn") { onOpenFullscreenSheet(IOSAlfredCatalog.toFullscreenEntry(piece)) }
                        }
                    }

                    GeometryReader { geo in
                        let baseW = max(240, geo.size.width)
                        ScrollView(.horizontal, showsIndicators: zoom > 1.01) {
                            VStack(spacing: 14) {
                                ForEach(strips, id: \.self) { file in
                                    #if canImport(UIKit)
                                    if let uiImg = IOSPianoScoreRegistry.loadEngravedImage(fileName: file) {
                                        Image(uiImage: uiImg)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: baseW * zoom)
                                            .background(Color.white)
                                            .onTapGesture {
                                                onOpenFullscreenSheet(IOSAlfredCatalog.toFullscreenEntry(piece))
                                            }
                                    }
                                    #endif
                                }
                            }
                            .frame(minWidth: baseW, alignment: .center)
                        }
                    }
                    .frame(height: estimatedScoreHeight(strips: strips) * zoom)
                }
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
            }
        }
        .padding(20)
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
    }

    private func estimatedScoreHeight(strips: [String]) -> CGFloat {
        #if canImport(UIKit)
        var total: CGFloat = 0
        for f in strips {
            if let img = IOSPianoScoreRegistry.loadEngravedImage(fileName: f), img.size.width > 10 {
                total += 760.0 * (img.size.height / img.size.width) + 14
            } else { total += 165 }
        }
        return max(130, min(980, total))
        #else
        return CGFloat(strips.count * 170)
        #endif
    }

    private func pillBtn(_ title: String, bg: Color, fg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(bg).foregroundStyle(fg)
                .clipShape(Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: bg == PracticeQuietTokens.gold ? 0 : 1))
        }.buttonStyle(.plain)
    }

    private func smallZoomBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PracticeQuietTokens.font(size: 12.5, weight: .medium))
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(PracticeQuietTokens.subtleBg)
                .foregroundStyle(PracticeQuietTokens.headingInk)
                .clipShape(Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}
