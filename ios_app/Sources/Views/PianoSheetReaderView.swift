import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct PianoSheetReaderView: View {
    @ObservedObject var piano: PianoPracticeEngine
    let isRegular: Bool
    let openFallingFullScreen: (PianoExerciseSpec) -> Void

    @State private var selectedScoreIdx: Int = 0
    @State private var selectedPage: Int = 1
    @State private var zoomScale: CGFloat = 1.0
    @State private var showFullPageSheet: Bool = false

    private var activeScore: PianoSheetScore {
        let all = PianoSheetLibrary.allScores
        return all[min(max(0, selectedScoreIdx), max(0, all.count - 1))]
    }

    var body: some View {
        let score = activeScore
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            scoreSelectorStrip
            scoreHeaderCard(score: score)
            segmentedLessonsGrid(score: score)
            sheetPageViewerCard(score: score)
        }
        .fullScreenCover(isPresented: $showFullPageSheet) {
            FullScreenSheetPageModal(score: score, currentPage: $selectedPage)
        }
    }

    private var scoreSelectorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(PianoSheetLibrary.allScores.enumerated()), id: \.element.id) { idx, item in
                    let active = idx == selectedScoreIdx
                    Button {
                        selectedScoreIdx = idx
                        selectedPage = 1
                        zoomScale = 1.0
                        AppllamaHaptics.selection()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(idx + 1). \(item.vietnameseTitle)")
                                .font(.caption.weight(.bold))
                            Text("\(item.pageCount) trang • \(item.segments.count) bài tập")
                                .font(.caption2)
                                .opacity(0.82)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(active ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceElevated)
                        .foregroundStyle(active ? AppllamaTokens.Semantic.accentForeground : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func scoreHeaderCard(score: PianoSheetScore) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(score.vietnameseTitle).font(.headline)
                    Text("\(score.composerAndArtist) • \(score.keyAndMeter)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppllamaTokens.Semantic.accent)
                }
                Spacer()
                Button {
                    let fullSpec = score.fullScoreExercise()
                    piano.selectSong(fullSpec)
                    openFallingFullScreen(fullSpec)
                } label: {
                    Label("Toàn màn hình Thác Nốt", systemImage: "sparkles.tv.fill")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
            }
            Text(score.overview).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button { let fullSpec = score.fullScoreExercise(); piano.selectSong(fullSpec); piano.toggleSongDemo() } label: {
                    Label(piano.isPlayingDemo && piano.selectedExercise.id == "\(score.id)_FULL" ? "Dừng nghe mẫu" : "Nghe mẫu trọn chủ đề",
                          systemImage: piano.isPlayingDemo && piano.selectedExercise.id == "\(score.id)_FULL" ? "stop.circle.fill" : "play.circle.fill")
                        .font(.caption.weight(.semibold))
                }.buttonStyle(.bordered)
                Button { showFullPageSheet = true } label: {
                    Label("Đọc bản nhạc toàn màn hình (\(score.pageCount) trang)", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                }.buttonStyle(.bordered)
            }
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private func segmentedLessonsGrid(score: PianoSheetScore) -> some View {
        let cols = isRegular ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)] : [GridItem(.flexible())]
        return VStack(alignment: .leading, spacing: 8) {
            Label("Chia thành \(score.segments.count) bài nhỏ dễ học & ghép 2 tay", systemImage: "list.number")
                .font(.subheadline.weight(.semibold))
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(score.segments) { seg in
                    let spec = seg.toExerciseSpec(scoreTitle: score.vietnameseTitle, composer: score.composerAndArtist)
                    let isSelected = piano.selectedExercise.id == seg.id
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(seg.title).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(seg.practiceBpm) BPM").font(.caption2).foregroundStyle(.secondary).appllamaTabular()
                        }
                        Text(seg.pageRangeLabel).font(.caption2.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                        Text(seg.guideTip).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        HStack(spacing: 6) {
                            Button {
                                selectedPage = seg.startPage
                                piano.selectSong(spec)
                                piano.toggleSongDemo()
                            } label: {
                                Label(piano.isPlayingDemo && isSelected ? "Dừng" : "Nghe mẫu", systemImage: "speaker.wave.2.fill")
                                    .font(.caption2.weight(.semibold))
                            }
                            .buttonStyle(.bordered)

                            Button {
                                selectedPage = seg.startPage
                                piano.selectSong(spec)
                            } label: {
                                Label(isSelected ? "Đang tập trên đàn" : "Đưa lên đàn 88 phím", systemImage: "pianokeys")
                                    .font(.caption2.weight(.semibold))
                            }
                            .buttonStyle(.bordered)

                            Button {
                                selectedPage = seg.startPage
                                piano.selectSong(spec)
                                openFallingFullScreen(spec)
                            } label: {
                                Label("Thác nốt", systemImage: "arrow.down.to.line.compact")
                                    .font(.caption2.weight(.bold))
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .appllamaCard(padding: AppllamaTokens.Space.s12)
                }
            }
        }
    }

    private func sheetPageViewerCard(score: PianoSheetScore) -> some View {
        let clampedPage = min(max(1, selectedPage), score.pageCount)
        let fileBase = score.pageFilenames[clampedPage - 1]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    selectedPage = max(1, clampedPage - 1); AppllamaHaptics.selection()
                } label: { Label("Trang trước", systemImage: "chevron.left") }
                .buttonStyle(.bordered).disabled(clampedPage <= 1)

                Spacer()
                Text("Trang \(clampedPage) / \(score.pageCount)").font(.subheadline.weight(.bold)).appllamaTabular()
                Spacer()

                Button {
                    selectedPage = min(score.pageCount, clampedPage + 1); AppllamaHaptics.selection()
                } label: { Label("Trang sau", systemImage: "chevron.right") }
                .buttonStyle(.bordered).disabled(clampedPage >= score.pageCount)
            }

            HStack {
                Text("Thu phóng bản phổ:").font(.caption).foregroundStyle(.secondary)
                Slider(value: $zoomScale, in: 1.0...2.2, step: 0.1)
                Button { showFullPageSheet = true } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }.buttonStyle(.bordered).accessibilityLabel("Mở trang nhạc toàn màn hình")
            }

            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                SheetPageImageView(baseName: fileBase)
                    .frame(maxWidth: .infinity)
                    .scaleEffect(zoomScale, anchor: .top)
            }
            .frame(minHeight: isRegular ? 560 : 380)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }
}

private struct SheetPageImageView: View {
    let baseName: String
    var body: some View {
        #if canImport(UIKit)
        if let uiImg = PianoSheetLibrary.loadPageImage(baseName: baseName) {
            Image(uiImage: uiImg)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("Trang bản nhạc \(baseName)")
        } else {
            Text("Chưa tìm thấy tệp trang nhạc \(baseName).jpg")
                .font(.caption).foregroundStyle(.secondary).padding(24)
        }
        #else
        Text(baseName)
        #endif
    }
}

private struct FullScreenSheetPageModal: View {
    let score: PianoSheetScore
    @Binding var currentPage: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .top) {
            Color.white.ignoresSafeArea()
            TabView(selection: $currentPage) {
                ForEach(1...score.pageCount, id: \.self) { p in
                    ScrollView { SheetPageImageView(baseName: score.pageFilenames[p - 1]).padding(.top, 52).padding(.bottom, 24) }.tag(p)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            HStack {
                Button { dismiss() } label: { Label("Đóng toàn màn hình", systemImage: "xmark.circle.fill") }.buttonStyle(.borderedProminent)
                Spacer()
                Text("\(score.vietnameseTitle) • Trang \(currentPage)/\(score.pageCount)")
                    .font(.caption.weight(.bold)).foregroundStyle(AppllamaTokens.Primitive.obsidian950).appllamaTabular()
            }
            .padding(.horizontal, 16).padding(.vertical, 10).background(.ultraThinMaterial)
        }
    }
}
