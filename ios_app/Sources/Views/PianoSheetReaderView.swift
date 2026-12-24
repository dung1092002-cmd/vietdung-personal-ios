import SwiftUI

struct PianoSheetReaderView: View {
    @ObservedObject var piano: PianoPracticeEngine
    let isRegular: Bool
    var contentRevision: Int = 0
    let openFallingFullScreen: (CompiledPianoScore, Int) -> Void

    @StateObject private var scorePlayer = ExpressiveScorePlayer()
    @State private var selectedEntryIdx: Int = 0
    @State private var isFullMode: Bool = true
    @State private var showRawCompare: Bool = false
    @State private var selectedPage: Int = 1
    @State private var showFullPageSheet: Bool = false

    private var activeEntry: IOSPianoLibraryEntry {
        let all = IOSPianoScoreRegistry.entries
        return all[min(max(0, selectedEntryIdx), max(0, all.count - 1))]
    }

    var body: some View {
        let _ = contentRevision
        let entry = activeEntry
        let useEngraved = entry.hasFullMusicXml && !showRawCompare && !entry.fullScore.engravedPageNames.isEmpty
        let totalPages = useEngraved ? entry.fullScore.engravedPageNames.count : max(1, entry.rawPageCount)

        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            scoreSelectorStrip
            Picker("Chế độ học", selection: $isFullMode) {
                Text("Bài Full (Toàn bài)").tag(true)
                Text("Chia đoạn (5 phần)").tag(false)
            }
            .pickerStyle(.segmented)
            .onChange(of: isFullMode) { _ in AppllamaHaptics.selection() }

            if isFullMode {
                fullScoreHeaderCard(entry: entry, useEngraved: useEngraved)
                sheetPageViewerCard(entry: entry, useEngraved: useEngraved, totalPages: totalPages)
            } else {
                segmentedLessonsGrid(entry: entry)
            }
        }
        .fullScreenCover(isPresented: $showFullPageSheet) {
            FullScreenEngravedSheetModal(entry: entry, piano: piano, player: scorePlayer, useEngraved: useEngraved, currentPage: $selectedPage)
        }
        .onChange(of: scorePlayer.currentMeasure) { mNum in
            guard useEngraved, scorePlayer.activeScoreId == entry.fullScore.id else { return }
            if let m = entry.fullScore.measures.first(where: { $0.measureNumber == mNum }),
               m.page != selectedPage, m.page >= 1, m.page <= totalPages {
                selectedPage = m.page
            }
        }
        .onDisappear { scorePlayer.stop() }
    }

    private var scoreSelectorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(IOSPianoScoreRegistry.entries.enumerated()), id: \.element.id) { idx, item in
                    let active = idx == selectedEntryIdx
                    Button {
                        scorePlayer.stop()
                        selectedEntryIdx = idx; selectedPage = 1; showRawCompare = false
                        AppllamaHaptics.selection()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.shortNavName).font(.caption.weight(.bold))
                            Text(item.hasFullMusicXml ? "MusicXML Full • \(item.fullScore.engravedPageNames.count) tr SMuFL" : "\(item.rawPageCount) trang")
                                .font(.caption2).opacity(0.84)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(active ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceElevated)
                        .foregroundStyle(active ? AppllamaTokens.Semantic.accentForeground : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func fullScoreHeaderCard(entry: IOSPianoLibraryEntry, useEngraved: Bool) -> some View {
        let playing = scorePlayer.activeScoreId == entry.fullScore.id
        return VStack(alignment: .leading, spacing: 8) {
            Text(entry.vietnameseTitle).font(.headline)
            Text("\(entry.composer) • \(entry.keyAndMeter)")
                .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
            Text(entry.overview).font(.caption).foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button { scorePlayer.togglePlay(entry.fullScore, engine: piano) } label: {
                        Label(playing ? "Dừng phát" : "Nghe Bài Full", systemImage: playing ? "stop.circle.fill" : "play.circle.fill")
                            .font(.caption.weight(.bold))
                    }.buttonStyle(.borderedProminent)

                    Button {
                        scorePlayer.stop()
                        openFallingFullScreen(entry.fullScore, 1)
                    } label: {
                        Label("Thác nốt Bài Full", systemImage: "sparkles.tv.fill").font(.caption.weight(.bold))
                    }.buttonStyle(.borderedProminent).tint(AppllamaTokens.Primitive.goldBrand)
                        .foregroundStyle(AppllamaTokens.Primitive.obsidian950)

                    Button { showFullPageSheet = true } label: {
                        Label("Toàn màn hình", systemImage: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.semibold))
                    }.buttonStyle(.bordered)

                    Button { scorePlayer.usePedal.toggle(); AppllamaHaptics.selection() } label: {
                        Label(scorePlayer.usePedal ? "Pedal: Bật" : "Pedal: Tắt", systemImage: "waveform").font(.caption.weight(.semibold))
                    }.buttonStyle(.bordered)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach([0.75, 1.0, 1.15], id: \.self) { sp in
                        let sel = abs(scorePlayer.speedScale - sp) < 0.03
                        Button("\(Int(sp * 100))%") { scorePlayer.speedScale = sp }
                            .font(.caption2.weight(.bold)).appllamaTabular()
                            .buttonStyle(.bordered).tint(sel ? AppllamaTokens.Semantic.accent : .secondary)
                    }
                    Divider().frame(height: 16)
                    ForEach([(0, "2 tay"), (1, "Tay phải"), (2, "Tay trái")], id: \.0) { mode, label in
                        Button(label) { scorePlayer.handMode = mode }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.bordered).tint(scorePlayer.handMode == mode ? AppllamaTokens.Semantic.accent : .secondary)
                    }
                }
            }

            Text(playing
                 ? "Đang phát chuẩn MusicXML • Ô \(scorePlayer.currentMeasure) / \(entry.fullScore.totalMeasures) (Pedal \(scorePlayer.usePedal ? "Bật" : "Tắt"), \(Int(scorePlayer.speedScale * 100))%)"
                 : (useEngraved ? "Chạm trực tiếp vào bất kỳ ô nhịp nào trên bản nhạc SMuFL để nghe từ ô đó." : "Đang xem ảnh bản gốc."))
                .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private func segmentedLessonsGrid(entry: IOSPianoLibraryEntry) -> some View {
        let cols = isRegular ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)] : [GridItem(.flexible())]
        return VStack(alignment: .leading, spacing: 8) {
            Label("Chia thành \(entry.fullScore.sections.count) đoạn chuẩn trích trực tiếp từ Bài Full", systemImage: "list.number")
                .font(.subheadline.weight(.semibold))
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(entry.fullScore.sections) { sec in
                    let sliced = entry.fullScore.sliceMeasures(start: sec.startMeasure, end: sec.endMeasure, subId: sec.id, subTitle: "\(entry.vietnameseTitle) • \(sec.title)")
                    let isPlayingSeg = scorePlayer.activeScoreId == sliced.id
                    VStack(alignment: .leading, spacing: 6) {
                        Text(sec.title).font(.subheadline.weight(.semibold))
                        Text(sec.rangeLabel).font(.caption2.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                        Text(sec.guideTip).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) { segPlayBtn(sliced: sliced, isPlayingSeg: isPlayingSeg); segPianoBtn(sliced: sliced); segFallingBtn(entry: entry, startMeasure: sec.startMeasure) }
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) { segPlayBtn(sliced: sliced, isPlayingSeg: isPlayingSeg); segPianoBtn(sliced: sliced) }
                                segFallingBtn(entry: entry, startMeasure: sec.startMeasure)
                            }
                        }
                    }
                    .appllamaCard(padding: AppllamaTokens.Space.s12)
                }
            }
        }
    }

    private func sheetPageViewerCard(entry: IOSPianoLibraryEntry, useEngraved: Bool, totalPages: Int) -> some View {
        let clamped = min(max(1, selectedPage), totalPages)
        let playing = scorePlayer.activeScoreId == entry.fullScore.id
        return VStack(alignment: .leading, spacing: 10) {
            Text(useEngraved ? "SMuFL • Trang \(clamped)/\(totalPages)" : "Ảnh gốc • Trang \(clamped)/\(totalPages)")
                .font(.subheadline.weight(.bold)).appllamaTabular()

            HStack(spacing: 8) {
                Button { showFullPageSheet = true } label: {
                    Label("Phóng to Toàn màn hình", systemImage: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.bold))
                }.buttonStyle(.borderedProminent)
                Spacer()
                if entry.hasFullMusicXml {
                    Button(showRawCompare ? "Về bản SMuFL" : "So ảnh gốc") {
                        showRawCompare.toggle(); selectedPage = 1
                    }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
                }
            }

            ZStack {
                EngravedSheetPageOverlayView(entry: entry, pageIndex1Based: clamped, useEngraved: useEngraved,
                    highlightedMeasure: playing ? scorePlayer.currentMeasure : -1,
                    onTapMeasure: { mNum in scorePlayer.play(entry.fullScore, startMeasure: mNum, engine: piano) })
                .scaledToFit().frame(maxWidth: .infinity, maxHeight: isRegular ? 640 : 480)

                HStack {
                    previewChevronBtn(isNext: false, disabled: clamped <= 1) { AppllamaHaptics.selection(); selectedPage = max(1, clamped - 1) }
                    Spacer()
                    previewChevronBtn(isNext: true, disabled: clamped >= totalPages) { AppllamaHaptics.selection(); selectedPage = min(totalPages, clamped + 1) }
                }.padding(.horizontal, 6)
            }.background(Color.white).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private func previewChevronBtn(isNext: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: isNext ? "chevron.right" : "chevron.left")
                .font(.system(size: 22, weight: .bold)).foregroundStyle(AppllamaTokens.Primitive.goldBrand)
                .frame(width: 42, height: 76)
                .background(AppllamaTokens.Primitive.navyBrand.opacity(disabled ? 0.22 : 0.72))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppllamaTokens.Primitive.goldBrand.opacity(0.65), lineWidth: 1.2))
        }
        .buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.30 : 0.94)
        .accessibilityLabel(isNext ? "Trang sau" : "Trang trước")
    }

    private func segPlayBtn(sliced: CompiledPianoScore, isPlayingSeg: Bool) -> some View {
        Button { scorePlayer.togglePlay(sliced, engine: piano) } label: {
            Label(isPlayingSeg ? "Dừng" : "Nghe đoạn", systemImage: "speaker.wave.2.fill").font(.caption2.weight(.semibold))
        }.buttonStyle(.bordered).fixedSize(horizontal: true, vertical: false)
    }

    private func segPianoBtn(sliced: CompiledPianoScore) -> some View {
        Button { scorePlayer.stop(); piano.selectSong(sliced.toExerciseSpec()) } label: {
            Label("Lên đàn 88", systemImage: "pianokeys").font(.caption2.weight(.semibold))
        }.buttonStyle(.bordered).fixedSize(horizontal: true, vertical: false)
    }

    private func segFallingBtn(entry: IOSPianoLibraryEntry, startMeasure: Int) -> some View {
        Button { scorePlayer.stop(); openFallingFullScreen(entry.fullScore, startMeasure) } label: {
            Label("Thác nốt", systemImage: "arrow.down.to.line.compact").font(.caption2.weight(.bold))
        }.buttonStyle(.borderedProminent).fixedSize(horizontal: true, vertical: false)
    }
}
