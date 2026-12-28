import SwiftUI

struct PianoSheetReaderView: View {
    @ObservedObject var piano: PianoPracticeEngine
    let isRegular: Bool
    var contentRevision: Int = 0
    let openFallingFullScreen: (CompiledPianoScore, Int) -> Void
    var openImprovWaterfall88: ((CompiledPianoScore) -> Void)? = nil

    @ObservedObject private var scorePlayer = ExpressiveScorePlayer.shared
    @ObservedObject private var libState = IOSPianoLibraryStateStore.shared
    @State private var selectedEntryId: String? = nil
    @State private var searchText: String = ""
    @State private var favoritesOnly: Bool = false
    @State private var sortMode: IOSPianoSortMode = .titleAsc
    @State private var isFullMode: Bool = true
    @State private var showRawCompare: Bool = false
    @State private var selectedPage: Int = 1
    @State private var showFullPageSheet: Bool = false

    private var selectedEntry: IOSPianoLibraryEntry? {
        guard let id = selectedEntryId else { return nil }
        return IOSPianoScoreRegistry.entries.first { $0.id == id }
    }

    var body: some View {
        let _ = contentRevision
        Group { if let entry = selectedEntry { detailView(for: entry) } else { libraryListView } }
        .fullScreenCover(isPresented: Binding(get: { showFullPageSheet && selectedEntry != nil }, set: { showFullPageSheet = $0 })) {
            if let entry = selectedEntry {
                let useEng = entry.hasFullMusicXml && !showRawCompare && !entry.fullScore.engravedPageNames.isEmpty
                FullScreenEngravedSheetModal(entry: entry, piano: piano, player: scorePlayer, useEngraved: useEng, currentPage: $selectedPage)
            }
        }
        .onChange(of: scorePlayer.currentMeasure) { mNum in
            guard let entry = selectedEntry, scorePlayer.activeScoreId == entry.fullScore.id else { return }
            let activeScore = entry.score(urtext: scorePlayer.urtextMode)
            let useEng = entry.hasFullMusicXml && !showRawCompare && !activeScore.engravedPageNames.isEmpty
            let total = useEng ? activeScore.engravedPageNames.count : max(1, entry.rawPageCount)
            let hit = activeScore.measures.first(where: { scorePlayer.playheadSec >= $0.startSec && scorePlayer.playheadSec < $0.endSec })
                ?? activeScore.measures.first(where: { $0.measureNumber == mNum })
            if useEng, let m = hit, m.page != selectedPage, m.page >= 1, m.page <= total { selectedPage = m.page }
        }
    }

    private var libraryListView: some View {
        let all = IOSPianoScoreRegistry.entries
        let rows = IOSPianoLibrarySearch.filterAndSort(entries: all, query: searchText, favoritesOnly: favoritesOnly, sort: sortMode, state: libState)
        let filtering = !searchText.trimmingCharacters(in: .whitespaces).isEmpty || favoritesOnly
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Text("Thư viện Piano").font(.system(.title3, design: .serif).weight(.semibold))
                Text(filtering ? "\(rows.count) / \(all.count) bản nhạc" : "\(all.count) bản nhạc")
                    .font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 4)
                    .background(AppllamaTokens.Semantic.surfaceSubtle).foregroundStyle(.secondary)
                    .clipShape(Capsule(style: .continuous)).appllamaTabular()
                Spacer()
            }
            searchAndFilterToolbar
            if rows.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.title2).foregroundStyle(.secondary)
                    Text("Không tìm thấy bản nhạc phù hợp.").font(.headline)
                    Text("Thử gõ tiếng Việt không dấu, tên tiếng Trung, Pinyin hoặc tác giả.").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Xóa bộ lọc") { searchText = ""; favoritesOnly = false; AppllamaHaptics.selection() }.buttonStyle(.borderedProminent)
                }.frame(maxWidth: .infinity).padding(.vertical, 24).appllamaCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { idx, entry in
                        libraryRow(entry: entry)
                        if idx < rows.count - 1 { Divider().padding(.leading, 68) }
                    }
                }.appllamaCard(padding: 6)
            }
        }
    }

    private var searchAndFilterToolbar: some View {
        let searchBox = HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Tìm tên bài, tên tiếng Trung hoặc tác giả...", text: $searchText)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12).frame(minHeight: 42)
        .background(AppllamaTokens.Semantic.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))

        let favBtn = Button { favoritesOnly.toggle(); AppllamaHaptics.selection() } label: {
            Label("Yêu thích", systemImage: favoritesOnly ? "star.fill" : "star").font(.caption.weight(.semibold))
                .padding(.horizontal, 12).frame(minHeight: 42)
                .background(favoritesOnly ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Semantic.surfaceElevated)
                .foregroundStyle(favoritesOnly ? AppllamaTokens.Primitive.obsidian950 : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
        }.buttonStyle(.plain)

        let sortMenu = Menu {
            ForEach(IOSPianoSortMode.allCases) { m in
                Button { sortMode = m; AppllamaHaptics.selection() } label: {
                    if m == sortMode { Label(m.rawValue, systemImage: "checkmark") } else { Text(m.rawValue) }
                }
            }
        } label: {
            Label(sortMode.rawValue, systemImage: "arrow.up.arrow.down").font(.caption.weight(.semibold)).lineLimit(1)
                .padding(.horizontal, 12).frame(minHeight: 42)
                .background(AppllamaTokens.Semantic.surfaceElevated).foregroundStyle(.primary)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
        }

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { searchBox; favBtn; sortMenu }
            VStack(spacing: 8) { searchBox; HStack(spacing: 8) { favBtn; sortMenu; Spacer() } }
        }
    }

    private func libraryRow(entry: IOSPianoLibraryEntry) -> some View {
        let isFav = libState.isFavorite(entry.id)
        let orig = entry.displayOriginalTitle
        return HStack(spacing: 12) {
            #if canImport(UIKit)
            if let img = IOSPianoCoverLoader.image(named: entry.coverFileName, slug: entry.pagePrefix) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(AppllamaTokens.Semantic.surfaceSubtle).frame(width: 48, height: 48)
                    .overlay(Image(systemName: "music.note").foregroundStyle(.secondary))
            }
            #endif
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(entry.displayVietnameseTitle).font(.subheadline.weight(.bold)).foregroundStyle(.primary).lineLimit(1)
                    if !orig.isEmpty { Text("(\(orig))").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                Text(isRegular ? entry.composer : "\(entry.composer)  •  \(entry.effectiveMeasures) ô")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if isRegular {
                Text("\(entry.effectiveMeasures) ô").font(.caption.weight(.semibold)).foregroundStyle(.secondary).appllamaTabular().frame(minWidth: 52, alignment: .trailing)
            }
            Button { libState.toggleFavorite(entry.id); AppllamaHaptics.selection() } label: {
                Image(systemName: isFav ? "star.fill" : "star").font(.body)
                    .foregroundStyle(isFav ? AppllamaTokens.Primitive.goldBrand : .secondary)
                    .frame(width: 36, height: 36)
            }.buttonStyle(.plain).accessibilityLabel(isFav ? "Bỏ yêu thích" : "Thêm yêu thích")
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10).padding(.vertical, 8).contentShape(Rectangle())
        .onTapGesture {
            scorePlayer.stop(); libState.recordOpened(entry.id)
            selectedEntryId = entry.id; selectedPage = 1; isFullMode = true; showRawCompare = false
            AppllamaHaptics.selection()
        }
    }

    private func detailView(for entry: IOSPianoLibraryEntry) -> some View {
        let activeScore = entry.score(urtext: scorePlayer.urtextMode)
        let useEng = entry.hasFullMusicXml && !showRawCompare && !activeScore.engravedPageNames.isEmpty
        let totalPages = useEng ? activeScore.engravedPageNames.count : max(1, entry.rawPageCount)
        let isFav = libState.isFavorite(entry.id)
        let playing = scorePlayer.activeScoreId == entry.fullScore.id
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            HStack {
                Button { scorePlayer.stop(); selectedEntryId = nil; AppllamaHaptics.selection() } label: {
                    Label("Thư viện Piano", systemImage: "chevron.left").font(.subheadline.weight(.semibold))
                }.buttonStyle(.bordered)
                Spacer()
                Button { libState.toggleFavorite(entry.id); AppllamaHaptics.selection() } label: {
                    Label(isFav ? "Đã thích" : "Yêu thích", systemImage: isFav ? "star.fill" : "star").font(.caption.weight(.semibold))
                }.buttonStyle(.bordered).tint(isFav ? AppllamaTokens.Primitive.goldBrand : .secondary)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(entry.displayVietnameseTitle).font(.title3.weight(.bold))
                    if !entry.displayOriginalTitle.isEmpty { Text("(\(entry.displayOriginalTitle))").font(.subheadline).foregroundStyle(.secondary) }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        metaChip(entry.composer)
                        if !entry.keyLabel.isEmpty { metaChip("Giọng: \(entry.keyLabel)") }
                        if !entry.meterLabel.isEmpty { metaChip("Nhịp: \(entry.meterLabel)") }
                        metaChip("\(entry.bpm) BPM"); metaChip("\(entry.effectiveMeasures) ô nhịp")
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button { isFullMode = true } label: { Text("Toàn bài").font(.caption.weight(.bold)) }.buttonStyle(.borderedProminent).tint(isFullMode ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Semantic.surfaceSubtle).foregroundStyle(isFullMode ? AppllamaTokens.Primitive.obsidian950 : .primary)
                        Button { isFullMode = false } label: { Text("Chia đoạn").font(.caption.weight(.bold)) }.buttonStyle(.borderedProminent).tint(!isFullMode ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Semantic.surfaceSubtle).foregroundStyle(!isFullMode ? AppllamaTokens.Primitive.obsidian950 : .primary)
                        Button { scorePlayer.togglePlay(activeScore, engine: piano) } label: { Label(playing ? "Dừng phát" : "Nghe bản nhạc", systemImage: playing ? "stop.fill" : "play.fill").font(.caption.weight(.bold)) }.buttonStyle(.borderedProminent)
                        Button { scorePlayer.stop(); openFallingFullScreen(activeScore, activeScore.measures.first?.measureNumber ?? 1) } label: { Label("Thác nốt", systemImage: "sparkles.tv.fill").font(.caption.weight(.bold)) }.buttonStyle(.bordered)
                        if let openImprovWaterfall88 {
                            Button { openImprovWaterfall88(activeScore) } label: { Label("Thác nước 88 phím", systemImage: "water.waves").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
                        }
                        Button { showFullPageSheet = true } label: { Label("Toàn màn hình", systemImage: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
                    }
                }
                PianoSheetDetailControlsView(score: activeScore, player: scorePlayer) {
                    scorePlayer.urtextMode.toggle()
                    if playing { scorePlayer.play(entry.score(urtext: scorePlayer.urtextMode), startMeasure: scorePlayer.currentMeasure, engine: piano) }
                }
            }.appllamaCard(padding: AppllamaTokens.Space.s12)

            if isFullMode {
                let clamped = min(max(1, selectedPage), totalPages)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Button { selectedPage = max(1, clamped - 1) } label: { Image(systemName: "chevron.left") }.buttonStyle(.bordered).disabled(clamped <= 1)
                        Text("Trang \(clamped) / \(totalPages)").font(.caption.weight(.bold)).appllamaTabular()
                        Button { selectedPage = min(totalPages, clamped + 1) } label: { Image(systemName: "chevron.right") }.buttonStyle(.bordered).disabled(clamped >= totalPages)
                        Spacer()
                        if entry.hasFullMusicXml { Button(showRawCompare ? "Sheet sạch" : "Ảnh gốc") { showRawCompare.toggle(); selectedPage = 1 }.font(.caption2.weight(.semibold)).buttonStyle(.bordered) }
                    }
                    ZStack {
                        EngravedSheetPageOverlayView(entry: entry, pageIndex1Based: clamped, useEngraved: useEng,
                            highlightedMeasure: playing ? scorePlayer.currentMeasure : -1,
                            onTapMeasure: { m in scorePlayer.play(activeScore, startMeasure: m, engine: piano) })
                        .scaledToFit().frame(maxWidth: .infinity)
                    }.background(Color.white).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onTapGesture { showFullPageSheet = true }
                }.appllamaCard(padding: AppllamaTokens.Space.s12)
            } else {
                LazyVGrid(columns: isRegular ? [GridItem(.flexible()), GridItem(.flexible())] : [GridItem(.flexible())], spacing: 10) {
                    ForEach(activeScore.sections) { sec in
                        let sliced = activeScore.sliceMeasures(start: sec.startMeasure, end: sec.endMeasure, subId: sec.id, subTitle: "\(entry.displayVietnameseTitle) • \(sec.title)")
                        VStack(alignment: .leading, spacing: 6) {
                            Text(sec.title).font(.subheadline.weight(.semibold))
                            Text(sec.rangeLabel).font(.caption2.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                            Text(sec.guideTip).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            HStack(spacing: 8) {
                                Button("Nghe") { scorePlayer.togglePlay(sliced, engine: piano) }.font(.caption2.weight(.semibold)).buttonStyle(.bordered)
                                Button("Thác nốt") { scorePlayer.stop(); openFallingFullScreen(activeScore, sec.startMeasure) }.font(.caption2.weight(.bold)).buttonStyle(.borderedProminent)
                            }
                        }.appllamaCard(padding: AppllamaTokens.Space.s12)
                    }
                }
            }
        }
    }

    private func metaChip(_ text: String) -> some View {
        Text(text).font(.caption2.weight(.medium)).padding(.horizontal, 9).padding(.vertical, 4)
            .background(AppllamaTokens.Semantic.surfaceSubtle).foregroundStyle(.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
