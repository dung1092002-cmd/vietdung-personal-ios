import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct EngravedSheetPageOverlayView: View {
    let entry: IOSPianoLibraryEntry
    let pageIndex1Based: Int
    let useEngraved: Bool
    let highlightedMeasure: Int
    let onTapMeasure: (Int) -> Void

    var body: some View {
        let pageMeasures = useEngraved
            ? entry.fullScore.measures.filter { $0.page == pageIndex1Based && $0.normW > 0.005 }
            : []

        Group {
            #if canImport(UIKit)
            if let uiImg = loadImage() {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFit()
                    .overlay(
                        GeometryReader { geo in
                            let w = geo.size.width
                            let h = geo.size.height
                            ZStack(alignment: .topLeading) {
                                Color.clear.contentShape(Rectangle())
                                if let active = pageMeasures.first(where: { $0.measureNumber == highlightedMeasure }) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(AppllamaTokens.Primitive.goldBrand.opacity(0.24))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .stroke(AppllamaTokens.Primitive.goldBrand, lineWidth: 2)
                                        )
                                        .frame(width: max(14, active.normW * w), height: max(22, active.normH * h))
                                        .offset(x: active.normX * w, y: active.normY * h)

                                    Text("Ô \(active.measureNumber)")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(AppllamaTokens.Primitive.obsidian950)
                                        .foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                                        .clipShape(Capsule(style: .continuous))
                                        .offset(x: max(2, active.normX * w), y: max(0, active.normY * h - 18))
                                }
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onEnded { val in
                                        guard !pageMeasures.isEmpty, w > 20, h > 20 else { return }
                                        let nx = Double(val.location.x / w)
                                        let ny = Double(val.location.y / h)
                                        if let hit = pageMeasures.first(where: {
                                            nx >= $0.normX && nx <= $0.normX + $0.normW &&
                                            ny >= $0.normY && ny <= $0.normY + $0.normH
                                        }) {
                                            AppllamaHaptics.selection()
                                            onTapMeasure(hit.measureNumber)
                                        }
                                    }
                            )
                        }
                    )
                    .accessibilityLabel("Trang bản nhạc \(pageIndex1Based) của \(entry.vietnameseTitle)")
            } else {
                Text("Chưa tìm thấy tệp trang nhạc.")
                    .font(.caption).foregroundStyle(.secondary).padding(24)
            }
            #else
            Text("\(entry.pagePrefix) trang \(pageIndex1Based)")
            #endif
        }
    }

    #if canImport(UIKit)
    private func loadImage() -> UIImage? {
        if useEngraved,
           pageIndex1Based >= 1,
           pageIndex1Based <= entry.fullScore.engravedPageNames.count {
            let name = entry.fullScore.engravedPageNames[pageIndex1Based - 1]
            if let img = IOSPianoScoreRegistry.loadEngravedImage(fileName: name) {
                return img
            }
        }
        let rawBase = String(format: "%@_p%02d", entry.pagePrefix, max(1, pageIndex1Based))
        return PianoSheetLibrary.loadPageImage(baseName: rawBase)
    }
    #endif
}

struct FullScreenEngravedSheetModal: View {
    let entry: IOSPianoLibraryEntry
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var player: ExpressiveScorePlayer
    let useEngraved: Bool
    @Binding var currentPage: Int
    @Environment(\.dismiss) private var dismiss

    private var totalPages: Int {
        useEngraved ? max(1, entry.fullScore.engravedPageNames.count) : max(1, entry.rawPageCount)
    }

    var body: some View {
        let clamped = min(max(1, currentPage), totalPages)
        let playing = player.activeScoreId == entry.fullScore.id

        ZStack(alignment: .top) {
            Color.white.ignoresSafeArea()
            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                EngravedSheetPageOverlayView(
                    entry: entry,
                    pageIndex1Based: clamped,
                    useEngraved: useEngraved,
                    highlightedMeasure: playing ? player.currentMeasure : -1,
                    onTapMeasure: { mNum in
                        player.play(entry.fullScore, startMeasure: mNum, engine: piano)
                    }
                )
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
                .padding(.bottom, 24)
            }

            HStack(spacing: 8) {
                Button { dismiss() } label: {
                    Label("Đóng", systemImage: "xmark.circle.fill").font(.caption.weight(.bold))
                }.buttonStyle(.borderedProminent)

                Button {
                    player.togglePlay(entry.fullScore, engine: piano)
                } label: {
                    Label(playing ? "Dừng" : "Nghe Full", systemImage: playing ? "stop.fill" : "play.fill")
                        .font(.caption.weight(.bold))
                }.buttonStyle(.borderedProminent).tint(AppllamaTokens.Primitive.goldBrand)
                    .foregroundStyle(AppllamaTokens.Primitive.obsidian950)

                Spacer()

                Button { currentPage = max(1, clamped - 1) } label: {
                    Image(systemName: "chevron.left")
                }.buttonStyle(.bordered).disabled(clamped <= 1)

                Text("\(clamped)/\(totalPages)")
                    .font(.caption.weight(.bold)).foregroundStyle(AppllamaTokens.Primitive.obsidian950).appllamaTabular()

                Button { currentPage = min(totalPages, clamped + 1) } label: {
                    Image(systemName: "chevron.right")
                }.buttonStyle(.bordered).disabled(clamped >= totalPages)
            }
            .padding(.horizontal, 12).padding(.vertical, 8).background(.ultraThinMaterial)
        }
        .onChange(of: player.currentMeasure) { mNum in
            guard useEngraved, player.activeScoreId == entry.fullScore.id else { return }
            if let m = entry.fullScore.measures.first(where: { $0.measureNumber == mNum }),
               m.page != currentPage, m.page >= 1, m.page <= totalPages {
                currentPage = m.page
            }
        }
    }
}
