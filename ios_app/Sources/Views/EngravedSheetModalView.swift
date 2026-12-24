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
                            let w = geo.size.width; let h = geo.size.height
                            ZStack(alignment: .topLeading) {
                                Color.clear.contentShape(Rectangle())
                                if let active = pageMeasures.first(where: { $0.measureNumber == highlightedMeasure }) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(AppllamaTokens.Primitive.goldBrand.opacity(0.24))
                                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(AppllamaTokens.Primitive.goldBrand, lineWidth: 2))
                                        .frame(width: max(14, active.normW * w), height: max(22, active.normH * h))
                                        .offset(x: active.normX * w, y: active.normY * h)
                                    Text("Ô \(active.measureNumber)")
                                        .font(.caption2.weight(.bold)).padding(.horizontal, 5).padding(.vertical, 1)
                                        .background(AppllamaTokens.Primitive.obsidian950).foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                                        .clipShape(Capsule(style: .continuous))
                                        .offset(x: max(2, active.normX * w), y: max(0, active.normY * h - 18))
                                }
                            }
                            .onTapGesture { loc in
                                guard !pageMeasures.isEmpty, w > 20, h > 20 else { return }
                                let nx = Double(loc.x / w); let ny = Double(loc.y / h)
                                if let hit = pageMeasures.first(where: { nx >= $0.normX && nx <= $0.normX + $0.normW && ny >= $0.normY && ny <= $0.normY + $0.normH }) {
                                    AppllamaHaptics.selection(); onTapMeasure(hit.measureNumber)
                                }
                            }
                        }
                    )
                    .accessibilityLabel("Trang bản nhạc \(pageIndex1Based) của \(entry.displayVietnameseTitle)")
            } else {
                Text("Chưa tìm thấy tệp trang nhạc.").font(.caption).foregroundStyle(.secondary).padding(24)
            }
            #else
            Text("\(entry.pagePrefix) trang \(pageIndex1Based)")
            #endif
        }
    }

    #if canImport(UIKit)
    private func loadImage() -> UIImage? {
        if useEngraved, pageIndex1Based >= 1, pageIndex1Based <= entry.fullScore.engravedPageNames.count {
            let name = entry.fullScore.engravedPageNames[pageIndex1Based - 1]
            if let img = IOSPianoScoreRegistry.loadEngravedImage(fileName: name) { return img }
        }
        return PianoSheetLibrary.loadPageImage(baseName: String(format: "%@_p%02d", entry.pagePrefix, max(1, pageIndex1Based)))
    }
    #endif
}

/// True edge-to-edge 1-page fullscreen sheet reader with fixed left/right V-shaped arrows (‹ ›),
/// pinch zoom (1x..2.5x), swipe page turning, and tap-center toggleable floating HUD.
struct FullScreenEngravedSheetModal: View {
    let entry: IOSPianoLibraryEntry
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var player: ExpressiveScorePlayer
    let useEngraved: Bool
    @Binding var currentPage: Int
    @Environment(\.dismiss) private var dismiss

    @State private var showHud: Bool = false
    @State private var zoomScale: CGFloat = 1.0
    @GestureState private var pinchDelta: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var dragStartOffset: CGSize = .zero

    private var totalPages: Int {
        useEngraved ? max(1, entry.fullScore.engravedPageNames.count) : max(1, entry.rawPageCount)
    }

    var body: some View {
        let clamped = min(max(1, currentPage), totalPages)
        let playing = player.activeScoreId == entry.fullScore.id
        let effectiveScale = min(2.5, max(1.0, zoomScale * pinchDelta))
        let pageBinding = Binding<Int>(
            get: { clamped },
            set: { next in
                let c = min(max(1, next), totalPages)
                if c != currentPage { currentPage = c; resetZoom() }
            }
        )

        ZStack {
            Color.white.ignoresSafeArea()
            GeometryReader { geo in
                let isLandscape = geo.size.width > geo.size.height
                // Reserve clean outer gutter in Landscape so fixed ‹ / › arrows never overlap measures
                let arrowGutter: CGFloat = isLandscape ? 64 : 8
                let contentW = max(140, geo.size.width - arrowGutter * 2)
                let contentH = max(140, geo.size.height - (isLandscape ? 8 : 68))

                TabView(selection: pageBinding) {
                    ForEach(1...totalPages, id: \.self) { page in
                        EngravedSheetPageOverlayView(
                            entry: entry, pageIndex1Based: page, useEngraved: useEngraved,
                            highlightedMeasure: playing ? player.currentMeasure : -1,
                            onTapMeasure: { mNum in player.play(entry.fullScore, startMeasure: mNum, engine: piano) }
                        )
                        .scaledToFit()
                        .frame(width: contentW, height: contentH)
                        .scaleEffect(effectiveScale)
                        .offset(zoomScale > 1.01 ? panOffset : .zero)
                        .simultaneousGesture(
                            MagnificationGesture()
                                .updating($pinchDelta) { val, state, _ in state = val }
                                .onEnded { val in
                                    zoomScale = min(2.5, max(1.0, zoomScale * val))
                                    if zoomScale <= 1.02 { resetZoom() }
                                }
                        )
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 12)
                                .onChanged { val in
                                    guard zoomScale > 1.01 else { return }
                                    panOffset = CGSize(width: dragStartOffset.width + val.translation.width,
                                                       height: dragStartOffset.height + val.translation.height)
                                }
                                .onEnded { _ in dragStartOffset = panOffset },
                            including: zoomScale > 1.01 ? .all : .none
                        )
                        .onTapGesture(count: 2) { withAnimation(.easeOut(duration: 0.18)) { resetZoom() } }
                        .onTapGesture(count: 1) { withAnimation(.easeInOut(duration: 0.18)) { showHud.toggle() } }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .tag(page)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Fixed V-shaped chevron arrows ‹ and › on both sides
                if isLandscape {
                    HStack {
                        sideChevronBtn(isNext: false, compact: false, disabled: clamped <= 1) { goPrev(clamped) }
                        Spacer()
                        sideChevronBtn(isNext: true, compact: false, disabled: clamped >= totalPages) { goNext(clamped) }
                    }
                    .padding(.horizontal, 6)
                    .frame(maxHeight: .infinity, alignment: .center)
                } else {
                    // Portrait: keep sheet 100% wide & place V-arrows cleanly at bottom corners
                    VStack {
                        Spacer()
                        HStack {
                            sideChevronBtn(isNext: false, compact: true, disabled: clamped <= 1) { goPrev(clamped) }
                            Spacer()
                            Text("\(clamped) / \(totalPages)")
                                .font(.caption.weight(.bold)).appllamaTabular()
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(AppllamaTokens.Primitive.obsidian950.opacity(0.62))
                                .foregroundStyle(.white).clipShape(Capsule(style: .continuous))
                            Spacer()
                            sideChevronBtn(isNext: true, compact: true, disabled: clamped >= totalPages) { goNext(clamped) }
                        }
                        .padding(.horizontal, 12).padding(.bottom, 12)
                    }
                }
            }
            .ignoresSafeArea()

            // Tap-center toggleable floating HUD
            if showHud {
                VStack {
                    HStack(spacing: 8) {
                        Button { dismiss() } label: {
                            Label("Đóng", systemImage: "xmark").font(.caption.weight(.bold))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                        }
                        .background(AppllamaTokens.Primitive.obsidian950.opacity(0.86))
                        .foregroundStyle(.white).clipShape(Capsule(style: .continuous))

                        Button { player.togglePlay(entry.fullScore, engine: piano) } label: {
                            Label(playing ? "Tạm dừng" : "Nghe", systemImage: playing ? "pause.fill" : "play.fill")
                                .font(.caption.weight(.bold)).padding(.horizontal, 12).padding(.vertical, 7)
                        }
                        .background(AppllamaTokens.Primitive.goldBrand)
                        .foregroundStyle(AppllamaTokens.Primitive.obsidian950).clipShape(Capsule(style: .continuous))

                    Text(playing ? "Đang phát..." : "Trang \(clamped)/\(totalPages)")
                        .font(.caption.weight(.bold)).appllamaTabular().padding(.horizontal, 12).padding(.vertical, 7)
                        .background(AppllamaTokens.Primitive.obsidian950.opacity(0.76)).foregroundStyle(.white).clipShape(Capsule(style: .continuous))
                    if zoomScale > 1.02 {
                        Button("Vừa màn") { withAnimation(.easeOut(duration: 0.18)) { resetZoom() } }
                            .font(.caption.weight(.bold)).padding(.horizontal, 11).padding(.vertical, 7)
                            .background(AppllamaTokens.Primitive.navyBrand.opacity(0.92)).foregroundStyle(.white).clipShape(Capsule(style: .continuous))
                    }
                }.padding(.top, 14)
                Spacer()
            }.transition(.opacity)
            }
        }
        .ignoresSafeArea().statusBarHidden(true)
        .onAppear {
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
        }
        .onChange(of: player.currentMeasure) { mNum in
            guard useEngraved, player.activeScoreId == entry.fullScore.id else { return }
            if let m = entry.fullScore.measures.first(where: { $0.measureNumber == mNum }),
               m.page != currentPage, m.page >= 1, m.page <= totalPages { currentPage = m.page; resetZoom() }
        }
    }

    private func goPrev(_ clamped: Int) { AppllamaHaptics.selection(); currentPage = max(1, clamped - 1); resetZoom() }
    private func goNext(_ clamped: Int) { AppllamaHaptics.selection(); currentPage = min(totalPages, clamped + 1); resetZoom() }

    private func sideChevronBtn(isNext: Bool, compact: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: isNext ? "chevron.right" : "chevron.left")
                .font(.system(size: compact ? 22 : 26, weight: .bold))
                .foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                .frame(width: compact ? 48 : 50, height: compact ? 48 : 88)
                .background(AppllamaTokens.Primitive.navyBrand.opacity(disabled ? 0.20 : 0.78))
                .clipShape(RoundedRectangle(cornerRadius: compact ? 24 : 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: compact ? 24 : 22, style: .continuous).stroke(AppllamaTokens.Primitive.goldBrand.opacity(0.65), lineWidth: 1.2))
        }
        .buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.28 : 0.96)
        .accessibilityLabel(isNext ? "Trang sau" : "Trang trước")
    }

    private func resetZoom() { zoomScale = 1.0; panOffset = .zero; dragStartOffset = .zero }
}
