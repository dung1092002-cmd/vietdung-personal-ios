import SwiftUI

struct PianoStudioView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient

    @State private var activeTab: Int = 0 // 0=Tổng quan, 1=Thư viện, 2=Ngẫu hứng, 3=Luyện đàn, 4=Lịch sử
    @State private var songTierFilter: String = "ALL"
    @State private var phaseFilter: Int = 0
    @State private var selectedLessonIdx: Int = 0
    @State private var shareTakeItem: PianoTakeRecord?
    @State private var fallingCoverTarget: FallingNotesLaunchTarget?

    var body: some View {
        GeometryReader { geo in
            let isLandscapeWide = geo.size.width >= 760 && geo.size.width >= geo.size.height
            let hPad: CGFloat = isLandscapeWide ? 14 : 12
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    studioTabStrip.padding(.horizontal, hPad)

                    switch activeTab {
                    case 0:
                        overviewSection(isWide: isLandscapeWide).padding(.horizontal, hPad)
                    case 1:
                        PianoSheetReaderView(piano: piano, isRegular: isLandscapeWide, contentRevision: study.contentRevision) { sc, startM in
                            fallingCoverTarget = FallingNotesLaunchTarget(score: sc, startMeasure: startM)
                        }.padding(.horizontal, hPad)
                    case 2:
                        PianoImprovStageView(piano: piano, midi: midi).padding(.horizontal, hPad)
                    case 3:
                        practiceSection(isWide: isLandscapeWide, hPad: hPad)
                    default:
                        historySection.padding(.horizontal, hPad)
                    }
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Piano")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if activeTab == 3 { transportBottomBar }
        }
        .sheet(item: $shareTakeItem) { take in
            PianoAiReviewSheet(take: take, ai: ai).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $fallingCoverTarget) { target in
            FallingNotesFullScreenView(piano: piano, score: target.score, initialMeasure: target.startMeasure)
        }
    }

    private var studioTabStrip: some View {
        let items: [(Int, String)] = [
            (0, "Tổng quan"),
            (1, "Thư viện (\(IOSPianoScoreRegistry.entries.count))"),
            (2, "Ngẫu hứng"),
            (3, "Luyện đàn"),
            (4, "Lịch sử (\(piano.history.count))")
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { idx, title in
                    let active = activeTab == idx
                    Button { activeTab = idx; AppllamaHaptics.selection() } label: {
                        Text(title).font(.caption.weight(.semibold)).lineLimit(1)
                            .padding(.horizontal, 13).frame(minHeight: 38)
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
        let hero = AppllamaHeroBanner(
            eyebrow: "BÀI ĐANG TẬP • \(piano.bpm) BPM", icon: "pianokeys.inverse",
            title: piano.selectedExercise.title, subtitle: piano.selectedExercise.displayGuide,
            actionTitle: "Vào phòng tập", actionIcon: "play.fill", onAction: { activeTab = 3 }
        )
        let statusCard = VStack(alignment: .leading, spacing: 10) {
            Text("Đàn & Lịch sử").font(.headline)
            HStack {
                Image(systemName: midiOk ? "cable.connector.horizontal" : "pianokeys").foregroundStyle(midiOk ? AppllamaTokens.Semantic.positive : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Yamaha P-45B").font(.subheadline.weight(.semibold))
                    Text(midiOk ? midi.connectedSources.joined(separator: ", ") : "Chưa cắm USB P-45B").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Mở") { activeTab = 2 }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
            Divider()
            HStack {
                Image(systemName: "checkmark.circle").foregroundStyle(AppllamaTokens.Semantic.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lịch sử luyện tập").font(.subheadline.weight(.semibold))
                    Text("\(piano.history.count) lượt đã lưu").font(.caption).foregroundStyle(.secondary).appllamaTabular()
                }
                Spacer()
                Button("Xem") { activeTab = 4 }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
        }.appllamaCard()

        let tileCols = isWide ? Array(repeating: GridItem(.flexible(), spacing: 10), count: 4) : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            if isWide { HStack(alignment: .top, spacing: 12) { hero; statusCard.frame(maxWidth: 340) } }
            else { hero; statusCard }

            Text("Chế độ luyện").font(.headline)
            LazyVGrid(columns: tileCols, spacing: 10) {
                modeTile("Thư viện Piano", "\(IOSPianoScoreRegistry.entries.count) bản nhạc", "Mở") { activeTab = 1 }
                modeTile("Ngẫu hứng", "88 phím Thác nước", "Chơi") { activeTab = 2 }
                modeTile("Luyện đàn", "12 bài & Thác nốt", "Luyện") { activeTab = 3 }
                modeTile("Giáo trình 60", "4 giai đoạn", "Chọn") { activeTab = 3 }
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

    private func practiceSection(isWide: Bool, hPad: CGFloat) -> some View {
        let allItems = PianoExerciseSpec.catalog
        let filtered = songTierFilter == "ALL" ? allItems : allItems.filter { $0.tier.rawValue == songTierFilter }
        let cols = isWide ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)] : [GridItem(.flexible())]
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            VStack(alignment: .leading, spacing: 10) {
                PianoAudioOutputCardView(piano: piano, synth: piano.synth, midi: midi)
                FiveLineStaffCardView(piano: piano)
            }.padding(.horizontal, hPad)
            InteractiveGrandKeyboardView(piano: piano).padding(.horizontal, 6)
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Tập từng bước (đợi bấm đúng phím)", isOn: $piano.guidedWaitMode).font(.caption.weight(.semibold)).appllamaCard(padding: AppllamaTokens.Space.s12)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        tierChip(title: "Tất cả (\(allItems.count))", key: "ALL")
                        ForEach(PianoSongTier.allCases) { tier in tierChip(title: tier.rawValue, key: tier.rawValue) }
                    }
                }
                LazyVGrid(columns: cols, spacing: 10) {
                    ForEach(filtered) { song in
                        let sel = piano.selectedExercise.id == song.id
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Text(song.title).font(.subheadline.weight(.semibold)); Spacer(); Text("\(song.defaultBpm) BPM").font(.caption2).foregroundStyle(.secondary).appllamaTabular() }
                            Text("\(song.composer) • \(song.steps.count) bước").font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                Button(sel ? "Đang chọn" : "Tập bài") { piano.selectSong(song) }.font(.caption.weight(.semibold)).buttonStyle(.borderedProminent)
                                Button("Nghe mẫu") { if !sel { piano.selectSong(song) }; piano.toggleSongDemo() }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
                            }
                        }.appllamaCard(padding: AppllamaTokens.Space.s12)
                    }
                }
                curriculumSection
            }.padding(.horizontal, hPad)
        }
    }

    private func tierChip(title: String, key: String) -> some View {
        let active = songTierFilter == key
        return Button { songTierFilter = key; AppllamaHaptics.selection() } label: {
            Text(title).font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6)
                .background(active ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceElevated)
                .foregroundStyle(active ? AppllamaTokens.Semantic.accentForeground : .primary)
                .clipShape(Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
        }.buttonStyle(.plain)
    }

    private var curriculumSection: some View {
        let filtered = phaseFilter == 0 ? study.pianoLessons : study.pianoLessons.filter { $0.phaseIndex == phaseFilter }
        let idx = min(max(0, selectedLessonIdx), max(0, filtered.count - 1))
        return VStack(alignment: .leading, spacing: 8) {
            Text("Giáo trình \(study.pianoLessons.count) bài").font(.headline)
            Picker("Giai đoạn", selection: $phaseFilter) {
                Text("Tất cả").tag(0); ForEach(1...4, id: \.self) { g in Text("GĐ \(g)").tag(g) }
            }.pickerStyle(.segmented).onChange(of: phaseFilter) { _ in selectedLessonIdx = 0 }
            if !filtered.isEmpty {
                let lesson = filtered[idx]
                Picker("Chọn bài", selection: $selectedLessonIdx) { ForEach(0..<filtered.count, id: \.self) { i in Text("Bài \(filtered[i].day): \(filtered[i].title)").tag(i) } }
                Text(lesson.formulaSheet).font(.caption).appllamaSubPanel()
                Button("Đưa lên đàn & Nghe mẫu") { piano.selectSong(PianoExerciseSpec.fromLesson(id: lesson.id, title: "Bài \(lesson.day): \(lesson.title)", tag: lesson.standardTag)); piano.toggleSongDemo() }.font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }
        }.appllamaCard()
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

    private var transportBottomBar: some View {
        HStack(spacing: 8) {
            Button { piano.toggleSongDemo() } label: { Label(piano.isPlayingDemo ? "Dừng" : "Mẫu", systemImage: piano.isPlayingDemo ? "stop.circle.fill" : "play.circle.fill").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
            Button { fallingCoverTarget = FallingNotesLaunchTarget(score: MusicXmlScoreParser.fromSimpleExercise(piano.selectedExercise), startMeasure: 1) } label: { Label("Thác nốt", systemImage: "sparkles.tv.fill").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
            Spacer(minLength: 4)
            Stepper("\(piano.bpm)", value: $piano.bpm, in: 40...180, step: 4).font(.caption.weight(.bold)).appllamaTabular().fixedSize()
            if !piano.armed { Button("Ghi") { piano.armRecording(freePlay: false) }.font(.caption.weight(.bold)).buttonStyle(.borderedProminent) }
            else { Button("Chấm") { piano.finishTake(interrupted: false) }.font(.caption.weight(.bold)).buttonStyle(.borderedProminent).tint(AppllamaTokens.Semantic.danger) }
        }.padding(.horizontal, 12).padding(.vertical, 8).background(.ultraThinMaterial)
    }
}
