import SwiftUI

struct PianoStudioView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient
    @StateObject private var alfredProgress = IOSAlfredProgressStore.shared
    @StateObject private var earStore = IOSEarTrainingStore.shared
    @ObservedObject private var scorePlayer = ExpressiveScorePlayer.shared

    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @State private var activeTab: Int = 0 // 0=Tổng quan, 1=Thư viện, 2=Ngẫu hứng, 3=Luyện đàn, 4=Lịch sử
    @State private var readerExpanded: Bool = false
    @State private var showCourseToc: Bool = false
    @State private var tocRailCollapsed: Bool = false
    @State private var pianoCollapsed: Bool = false
    @State private var mobileSubTab: Int = 0
    @State private var activeSectionKey: String = "theory"
    @State private var shareTakeItem: PianoTakeRecord?
    @State private var fallingCoverTarget: FallingNotesLaunchTarget?
    @State private var alfredFullscreenEntry: IOSPianoLibraryEntry?
    @State private var alfredSheetPage: Int = 1

    var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 760 && geo.size.width >= geo.size.height
            let hPad: CGFloat = isWide ? 16 : 12
            if activeTab == 3 {
                practiceViewport(size: geo.size, isWide: isWide, hPad: hPad)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                        studioTabStrip.padding(.horizontal, hPad)
                        switch activeTab {
                        case 0: overviewSection(isWide: isWide).padding(.horizontal, hPad)
                        case 1:
                            PianoSheetReaderView(piano: piano, isRegular: isWide, contentRevision: study.contentRevision, openFallingFullScreen: { sc, startM in
                                fallingCoverTarget = FallingNotesLaunchTarget(score: sc, startMeasure: startM)
                            }, openImprovWaterfall88: { sc in
                                if scorePlayer.activeScoreId != sc.id { scorePlayer.play(sc, engine: piano) }
                                activeTab = 2
                            }).padding(.horizontal, hPad)
                        case 2: PianoImprovStageView(piano: piano, midi: midi).padding(.horizontal, hPad)
                        default: historySection.padding(.horizontal, hPad)
                        }
                    }
                    .padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .top)
                }
            }
        }
        .background(activeTab == 3 ? PracticeQuietTokens.creamBg : AppllamaTokens.Semantic.canvas)
        .navigationTitle("Piano")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: piano.lastPressedNote) { note in
            if activeTab == 3, !readerExpanded, !piano.armed, let n = note { earStore.submitNote(n) }
        }
        .sheet(isPresented: $showCourseToc) {
            PracticeCourseTocSheet(progress: alfredProgress) { lid in selectAlfredLesson(lid); readerExpanded = true }
                .preferredColorScheme(themeMode == "light" ? .light : (themeMode == "dark" ? .dark : nil))
        }
        .sheet(item: $shareTakeItem) { take in
            PianoAiReviewSheet(take: take, ai: ai)
                .preferredColorScheme(themeMode == "light" ? .light : (themeMode == "dark" ? .dark : nil))
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $fallingCoverTarget) { t in
            FallingNotesFullScreenView(piano: piano, score: t.score, initialMeasure: t.startMeasure)
        }
        .fullScreenCover(item: $alfredFullscreenEntry) { entry in
            FullScreenEngravedSheetModal(entry: entry, piano: piano, player: scorePlayer, useEngraved: true, currentPage: $alfredSheetPage)
        }
    }

    private func practiceViewport(size: CGSize, isWide: Bool, hPad: CGFloat) -> some View {
        let cur = IOSAlfredCatalog.findLesson(alfredProgress.currentLessonId)
        let showPiano = shouldShowVirtualPiano(current: cur?.lesson, isWide: isWide)
        return VStack(alignment: .leading, spacing: 12) {
            studioTabStrip
            if readerExpanded, let hit = cur {
                PracticeLessonReaderView(
                    book: hit.book, unit: hit.unit, lesson: hit.lesson, containerWidth: size.width - hPad * 2,
                    progress: alfredProgress, piano: piano, player: scorePlayer,
                    activeSectionKey: $activeSectionKey, tocRailCollapsed: $tocRailCollapsed,
                    onOpenCourseToc: { showCourseToc = true }, onCollapseReader: { readerExpanded = false },
                    onStepLesson: { delta in stepLesson(delta) },
                    onPracticePieceOnPiano: { pc in activeSectionKey = "practice_piece"; pianoCollapsed = false; loadPieceToVirtualPiano(pc) },
                    onOpenWaterfall: { sc in fallingCoverTarget = FallingNotesLaunchTarget(score: sc, startMeasure: 1) },
                    onOpenFullscreenSheet: { entry in alfredSheetPage = 1; alfredFullscreenEntry = entry }
                ).frame(maxHeight: .infinity)
            } else {
                PracticeTabCollapsedView(
                    ear: earStore, progress: alfredProgress, piano: piano,
                    isWide: isWide, mobileSubTab: $mobileSubTab,
                    onOpenReader: { readerExpanded = true }, onOpenToc: { showCourseToc = true }
                )
                if !showPiano { Spacer(minLength: 0) }
            }
            if showPiano { PracticeVirtualPianoDock(piano: piano, isCollapsed: $pianoCollapsed, isCompact: size.width < 740) }
        }
        .padding(.horizontal, hPad).padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func shouldShowVirtualPiano(current: IOSAlfredLesson?, isWide: Bool) -> Bool {
        if readerExpanded {
            guard let lesson = current, lesson.hasPlayableActivity else { return false }
            if (lesson.lessonMode ?? "").caseInsensitiveCompare("mixed") == .orderedSame {
                return lesson.sectionRequiresKeyboard(activeSectionKey)
            }
            return lesson.requiresKeyboard ?? false
        }
        if !isWide && mobileSubTab == 1 { return false }
        return earStore.mode == .melodyRecall
    }

    private func selectAlfredLesson(_ id: String) {
        guard let hit = IOSAlfredCatalog.findLesson(id) else { return }
        scorePlayer.stop()
        alfredProgress.currentLessonId = hit.lesson.id
        alfredProgress.save()
        activeSectionKey = (hit.lesson.requiresKeyboard ?? false) ? "practice_piece" : "theory"
        if let firstPiece = hit.lesson.pieces?.first { loadPieceToVirtualPiano(firstPiece) }
    }

    private func stepLesson(_ delta: Int) {
        let all = IOSAlfredCatalog.allLessons()
        guard !all.isEmpty else { return }
        let idx = all.firstIndex(where: { $0.lesson.id == alfredProgress.currentLessonId }) ?? 0
        selectAlfredLesson(all[min(max(0, idx + delta), all.count - 1)].lesson.id)
    }

    private func loadPieceToVirtualPiano(_ piece: IOSAlfredPieceSpec) {
        piano.selectSong(IOSAlfredCatalog.loadPieceScore(piece).toExerciseSpec())
    }

    private var studioTabStrip: some View {
        let items: [(Int, String)] = [(0, "Tổng quan"), (1, "Thư viện (\(IOSPianoScoreRegistry.entries.count))"), (2, "Ngẫu hứng"), (3, "Luyện đàn"), (4, "Lịch sử (\(piano.history.count))")]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { idx, title in
                    let active = activeTab == idx
                    Button { activeTab = idx; AppllamaHaptics.selection() } label: {
                        Text(title).font(.caption.weight(.semibold)).lineLimit(1).padding(.horizontal, 13).frame(minHeight: 38)
                            .background(active ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceElevated)
                            .foregroundStyle(active ? AppllamaTokens.Semantic.accentForeground : .primary)
                            .clipShape(Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func overviewSection(isWide: Bool) -> some View {
        let midiOk = !midi.connectedSources.isEmpty
        let totalAlfred = max(253, IOSAlfredCatalog.allLessons().count)
        let hero = AppllamaHeroBanner(eyebrow: "BÀI ĐANG TẬP • \(piano.bpm) BPM", icon: "pianokeys.inverse", title: piano.selectedExercise.title, subtitle: piano.selectedExercise.displayGuide, actionTitle: "Vào phòng tập", actionIcon: "play.fill", onAction: { activeTab = 3 })
        let statusCard = VStack(alignment: .leading, spacing: 10) {
            Text("Đàn & Lịch sử").font(.headline)
            HStack {
                Image(systemName: midiOk ? "cable.connector.horizontal" : "pianokeys").foregroundStyle(midiOk ? AppllamaTokens.Semantic.positive : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Yamaha P-45B").font(.subheadline.weight(.semibold))
                    Text(midiOk ? midi.connectedSources.joined(separator: ", ") : "Chưa cắm USB P-45B").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(); Button("Mở") { activeTab = 2 }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
            Divider()
            HStack {
                Image(systemName: "checkmark.circle").foregroundStyle(AppllamaTokens.Semantic.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lịch sử luyện tập").font(.subheadline.weight(.semibold))
                    Text("\(piano.history.count) lượt đã lưu").font(.caption).foregroundStyle(.secondary).appllamaTabular()
                }
                Spacer(); Button("Xem") { activeTab = 4 }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
        }.appllamaCard()

        let tileCols = isWide ? Array(repeating: GridItem(.flexible(), spacing: 10), count: 4) : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            if isWide { HStack(alignment: .top, spacing: 12) { hero; statusCard.frame(maxWidth: 340) } } else { hero; statusCard }
            Text("Chế độ luyện").font(.headline)
            LazyVGrid(columns: tileCols, spacing: 10) {
                modeTile("Thư viện Piano", "\(IOSPianoScoreRegistry.entries.count) bản nhạc", "Mở") { activeTab = 1 }
                modeTile("Ngẫu hứng", "88 phím Thác nước", "Chơi") { activeTab = 2 }
                modeTile("Luyện cảm âm", "Nghe nốt & Hợp âm", "Luyện") { activeTab = 3; readerExpanded = false }
                modeTile("Giáo trình Alfred", "\(totalAlfred) bài Cấp 1 & 2", "Học") { activeTab = 3; readerExpanded = true }
            }
            FiveLineStaffCardView(piano: piano)
            PianoTwoOctaveView(piano: piano, height: isWide ? 148 : 128)
        }
    }

    private func modeTile(_ title: String, _ sub: String, _ cta: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Button(cta, action: action).font(.caption2.weight(.bold)).buttonStyle(.bordered)
        }.appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if piano.history.isEmpty {
                AppllamaEmptyStateCard(icon: "music.mic", title: "Chưa có bản thu nào", detail: "Chơi ở mục Ngẫu hứng hoặc Luyện đàn và bấm Ghi âm để lưu lại.")
            } else {
                ForEach(piano.history) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.subheadline.weight(.semibold))
                            Text(item.freePlay ? "\(item.events.count) nốt tự do • \(item.bpm) BPM" : "Khớp \(item.matchedCount)/\(max(1, item.denominator)) • \(item.bpm) BPM").font(.caption).foregroundStyle(.secondary).appllamaTabular()
                        }
                        Spacer()
                        Button { shareTakeItem = item } label: { Label("Hỏi Cún", systemImage: "sparkles") }.font(.caption).buttonStyle(.bordered)
                    }.appllamaCard(padding: AppllamaTokens.Space.s12)
                }
            }
        }
    }
}
