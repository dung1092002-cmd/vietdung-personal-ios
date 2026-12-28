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
        var seenM = Set<Int>()
        let pageMeasures = useEngraved ? entry.fullScore.measures.filter { $0.page == pageIndex1Based && $0.normW > 0.005 && seenM.insert($0.measureNumber).inserted } : []
        return Group {
            #if canImport(UIKit)
            if let uiImg = loadImage() {
                Image(uiImage: uiImg).resizable().scaledToFit()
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
                                    Text("Ô \(active.measureNumber)").font(.caption2.weight(.bold)).padding(.horizontal, 5).padding(.vertical, 1)
                                        .background(AppllamaTokens.Primitive.obsidian950).foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                                        .clipShape(Capsule(style: .continuous)).offset(x: max(2, active.normX * w), y: max(0, active.normY * h - 18))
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
            if let img = IOSPianoScoreRegistry.loadEngravedImage(fileName: entry.fullScore.engravedPageNames[pageIndex1Based - 1]) { return img }
        }
        return PianoSheetLibrary.loadPageImage(baseName: String(format: "%@_p%02d", entry.pagePrefix, max(1, pageIndex1Based)))
    }
    #endif
}

private struct SystemStripRowView: View {
    let strip: IOSSystemStrip
    let width: CGFloat
    let activeMeasure: Int
    let measureFrac: Double
    let onTapMeasure: (Int) -> Void

    var body: some View {
        let ratio = CGFloat(max(40, strip.height)) / CGFloat(max(100, strip.width))
        let h = max(36, width * ratio)
        #if canImport(UIKit)
        if let uiImg = IOSPianoScoreRegistry.loadEngravedImage(fileName: strip.file) {
            Image(uiImage: uiImg).resizable().scaledToFit().frame(width: width, height: h)
                .overlay(
                    ZStack(alignment: .topLeading) {
                        Color.clear.contentShape(Rectangle())
                        if let slot = strip.measures.first(where: { $0.n == activeMeasure }) {
                            let cx = CGFloat(slot.x + slot.w * measureFrac) * width
                            Rectangle().fill(AppllamaTokens.Primitive.sheetCursorBlue.opacity(0.92))
                                .frame(width: 2.2, height: h * 0.72).offset(x: cx - 1.1, y: h * 0.14)
                            Circle().fill(AppllamaTokens.Primitive.sheetCursorBlue.opacity(0.75))
                                .frame(width: 16, height: 16).offset(x: cx - 8, y: h * 0.85)
                        }
                    }
                    .onTapGesture { loc in
                        let nx = Double(loc.x / max(1, width))
                        if let hit = strip.measures.first(where: { nx >= $0.x && nx <= $0.x + $0.w })
                            ?? strip.measures.min(by: { abs(($0.x + $0.w * 0.5) - nx) < abs(($1.x + $1.w * 0.5) - nx) }) {
                            AppllamaHaptics.selection(); onTapMeasure(hit.n)
                        }
                    }
                )
        }
        #else
        Color.clear.frame(width: width, height: h)
        #endif
    }
}

/// Pure-white fullscreen sheet reader: centered serif title, wide system strips paginated per screen,
/// sky-blue vertical teardrop cursor, and floating dark-indigo bottom pill bar.
struct FullScreenEngravedSheetModal: View {
    let entry: IOSPianoLibraryEntry
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var player: ExpressiveScorePlayer
    let useEngraved: Bool
    @Binding var currentPage: Int
    @Environment(\.dismiss) private var dismiss

    @State private var systems: [IOSSystemStrip] = []
    @State private var screenIndex: Int = 0
    @State private var loopScreenOn: Bool = false

    private var activeScore: CompiledPianoScore { entry.score(urtext: player.urtextMode) }
    private var playing: Bool { player.activeScoreId == entry.fullScore.id }
    private var headerTitle: String { entry.displayOriginalTitle.isEmpty ? entry.displayVietnameseTitle : entry.displayOriginalTitle }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea(.all)
            GeometryReader { geo in
                let padX: CGFloat = max(20, geo.size.width * 0.025)
                let availW = max(220, geo.size.width - padX * 2)
                let topH: CGFloat = 46; let pillReserve: CGFloat = 76
                let availH = max(140, geo.size.height - topH - pillReserve)
                let pages = useEngraved && !systems.isEmpty ? IOSSheetSystemsLoader.buildScreenPages(systems: systems, availW: availW, availH: availH, gap: 6) : []
                let totalScreens = pages.isEmpty ? max(1, useEngraved ? entry.fullScore.engravedPageNames.count : entry.rawPageCount) : pages.count
                let clamped = min(max(0, screenIndex), totalScreens - 1)
                let activeFrac = currentMeasureFraction()

                VStack(spacing: 0) {
                    ZStack {
                        HStack {
                            Text(entry.displayVietnameseTitle).font(.caption).foregroundStyle(Color.gray.opacity(0.8)).lineLimit(1)
                            Spacer()
                            Text("Trang \(clamped + 1) / \(totalScreens)").font(.caption.weight(.medium)).appllamaTabular().foregroundStyle(Color.gray.opacity(0.85))
                        }
                        Text(headerTitle).font(.system(size: 22, weight: .regular, design: .serif)).foregroundStyle(AppllamaTokens.Primitive.navyBrand).lineLimit(1)
                    }
                    .padding(.horizontal, padX).frame(height: topH)

                    ZStack {
                        if !pages.isEmpty {
                            TabView(selection: Binding(get: { clamped }, set: { screenIndex = min(max(0, $0), totalScreens - 1) })) {
                                ForEach(0..<pages.count, id: \.self) { pIdx in
                                    VStack(spacing: 6) {
                                        ForEach(pages[pIdx]) { strip in
                                            SystemStripRowView(strip: strip, width: availW, activeMeasure: playing ? player.currentMeasure : -1, measureFrac: activeFrac) { player.play(activeScore, startMeasure: $0, engine: piano) }
                                        }
                                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center).tag(pIdx)
                                }
                            }.tabViewStyle(.page(indexDisplayMode: .never))
                        } else {
                            let p1 = min(max(1, currentPage), totalScreens)
                            EngravedSheetPageOverlayView(entry: entry, pageIndex1Based: p1, useEngraved: useEngraved, highlightedMeasure: playing ? player.currentMeasure : -1) { player.play(activeScore, startMeasure: $0, engine: piano) }.frame(width: availW, height: availH)
                        }

                        if totalScreens > 1 {
                            HStack {
                                chevronBtn(isNext: false, disabled: clamped <= 0) { if !pages.isEmpty { screenIndex = max(0, clamped - 1) } else { currentPage = max(1, currentPage - 1) } }
                                Spacer()
                                chevronBtn(isNext: true, disabled: clamped >= totalScreens - 1) { if !pages.isEmpty { screenIndex = min(totalScreens - 1, clamped + 1) } else { currentPage = min(totalScreens, currentPage + 1) } }
                            }.padding(.horizontal, 6)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Spacer(minLength: pillReserve - 10)
                }
                .onChange(of: player.currentMeasure) { mNum in
                    guard playing, !pages.isEmpty else { return }
                    if let idx = pages.firstIndex(where: { $0.contains(where: { $0.measures.contains(where: { $0.n == mNum }) }) }), idx != screenIndex {
                        screenIndex = idx
                    }
                }
                .overlay(alignment: .bottom) {
                    floatingPill(currentPageSystems: pages.isEmpty ? [] : pages[clamped])
                        .padding(.bottom, 16)
                }
            }
        }
        .ignoresSafeArea(.all).statusBarHidden(true).persistentSystemOverlays(.hidden)
        .onAppear {
            systems = IOSSheetSystemsLoader.loadSystems(prefix: entry.pagePrefix)
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
            #endif
            if IOSOrientationHelper.isPhone { IOSOrientationHelper.requestLandscape() }
        }
        .onDisappear {
            if loopScreenOn { player.loopRange = nil }
            if IOSOrientationHelper.isPhone { IOSOrientationHelper.requestAll() }
        }
    }

    private func currentMeasureFraction() -> Double {
        let s = activeScore
        let hit = s.measures.first(where: { player.playheadSec >= $0.startSec && player.playheadSec < $0.endSec })
            ?? s.measures.first(where: { $0.measureNumber == player.currentMeasure })
        guard playing, let mt = hit, mt.endSec > mt.startSec else { return 0 }
        return min(1, max(0, (player.playheadSec - mt.startSec) / (mt.endSec - mt.startSec)))
    }

    private func floatingPill(currentPageSystems: [IOSSystemStrip]) -> some View {
        HStack(spacing: 14) {
            Button {
                loopScreenOn.toggle()
                let nums = currentPageSystems.flatMap { $0.measures.map(\.n) }
                if loopScreenOn, let lo = nums.min(), let hi = nums.max() { player.loopRange = lo...hi }
                else { player.loopRange = nil }
            } label: { Image(systemName: "repeat").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white.opacity(loopScreenOn ? 1.0 : 0.65)).frame(width: 34, height: 34) }
            .accessibilityLabel("Lặp màn hình hiện tại")

            Button { player.play(activeScore, startMeasure: nil, engine: piano); screenIndex = 0 } label: {
                Image(systemName: "backward.end.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 34, height: 34)
            }.accessibilityLabel("Phát lại từ đầu")

            Button { player.togglePlay(activeScore, engine: piano) } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill").font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppllamaTokens.Primitive.sheetPillBg)
                    .frame(width: 44, height: 44).background(Color.white).clipShape(Circle())
            }.accessibilityLabel(playing ? "Tạm dừng" : "Phát")

            Button { player.usePedal.toggle(); AppllamaHaptics.selection() } label: {
                HStack(spacing: 3) {
                    Capsule().frame(width: 3.2, height: 12); Capsule().frame(width: 3.2, height: 18); Capsule().frame(width: 3.2, height: 10)
                }.foregroundStyle(AppllamaTokens.Primitive.sheetCursorBlue.opacity(player.usePedal ? 1.0 : 0.42)).frame(width: 34, height: 34)
            }.accessibilityLabel("Bật tắt Pedal")

            Button { dismiss() } label: {
                Image(systemName: "arrow.down.right.and.arrow.up.left").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 34, height: 34)
            }.accessibilityLabel("Thoát toàn màn hình")
        }
        .padding(.horizontal, 16).padding(.vertical, 6)
        .background(AppllamaTokens.Primitive.sheetPillBg)
        .clipShape(Capsule(style: .continuous))
    }

    private func chevronBtn(isNext: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: isNext ? "chevron.right" : "chevron.left").font(.system(size: 15, weight: .bold))
                .foregroundStyle(AppllamaTokens.Primitive.navyBrand.opacity(0.72))
                .frame(width: 34, height: 58).background(Color.gray.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.22 : 0.90)
    }
}
