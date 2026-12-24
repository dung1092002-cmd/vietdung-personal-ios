import SwiftUI

struct PianoStudioView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient

    @State private var activeTab: Int = 0
    @State private var songTierFilter: String = "ALL"
    @State private var phaseFilter: Int = 0
    @State private var selectedLessonIdx: Int = 0
    @State private var shareTakeItem: PianoTakeRecord?
    @State private var fallingCoverTarget: FallingNotesLaunchTarget?

    var body: some View {
        GeometryReader { geo in
            let useTwoCols = geo.size.width >= 720 && geo.size.width >= geo.size.height
            let hPad: CGFloat = useTwoCols ? 14 : 12
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                        midiStatusHeader
                        PianoAudioOutputCardView(piano: piano, synth: piano.synth, midi: midi)
                        FiveLineStaffCardView(piano: piano)
                    }
                    .padding(.horizontal, hPad)

                    InteractiveGrandKeyboardView(piano: piano).padding(.horizontal, 6)

                    VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                        guidedPracticeBar
                        studioTabStrip
                        switch activeTab {
                        case 0: featuredSongsSection(useTwoCols: useTwoCols)
                        case 1: PianoSheetReaderView(piano: piano, isRegular: useTwoCols, contentRevision: study.contentRevision) { sc, startM in
                            fallingCoverTarget = FallingNotesLaunchTarget(score: sc, startMeasure: startM)
                        }
                        case 2: curriculumSection
                        case 3: historySection
                        default: usbAndAudioGuideSection
                        }
                    }
                    .padding(.horizontal, hPad)
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Piano P-45B")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { transportBottomBar }
        .sheet(item: $shareTakeItem) { take in
            PianoAiReviewSheet(take: take, ai: ai).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $fallingCoverTarget) { target in
            FallingNotesFullScreenView(piano: piano, score: target.score, initialMeasure: target.startMeasure)
        }
    }

    private var studioTabStrip: some View {
        let items: [(Int, String)] = [(0, "Bản nhạc (12)"), (1, "Đọc sheet (\(IOSPianoScoreRegistry.entries.count))"), (2, "Giáo trình (\(study.pianoLessons.count))"), (3, "Lịch sử (\(piano.history.count))"), (4, "Hướng dẫn")]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { idx, title in
                    let active = activeTab == idx
                    Button { activeTab = idx; AppllamaHaptics.selection() } label: {
                        Text(title).font(.caption.weight(.semibold)).lineLimit(1).padding(.horizontal, 14).frame(minHeight: 40)
                            .background(active ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceElevated)
                            .foregroundStyle(active ? AppllamaTokens.Semantic.accentForeground : .primary)
                            .clipShape(Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private var midiStatusHeader: some View {
        HStack(spacing: AppllamaTokens.Space.s12) {
            Image(systemName: midi.connectedSources.isEmpty ? "pianokeys.inverse" : "cable.connector.horizontal")
                .foregroundStyle(midi.connectedSources.isEmpty ? .secondary : AppllamaTokens.Semantic.positive)
            VStack(alignment: .leading, spacing: 2) {
                Text(midi.connectedSources.isEmpty ? "Đàn giả lập iPad sẵn sàng (cắm cáp USB P-45B để phím nhảy 1:1 theo đàn thật)" : "Đã nối đàn thật: \(midi.connectedSources.joined(separator: ", "))").font(.subheadline.weight(.semibold))
                Text(piano.statusText).font(.caption).foregroundStyle(.secondary).appllamaTabular()
            }
            Spacer()
            Button { midi.refreshSources(); piano.synth.refreshRouteInfo(); AppllamaHaptics.selection() } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(.bordered)
        }.appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var guidedPracticeBar: some View {
        HStack(spacing: AppllamaTokens.Space.s12) {
            Toggle("Tập từng bước (đợi bấm đúng phím)", isOn: $piano.guidedWaitMode).font(.caption.weight(.semibold))
            Spacer()
            if piano.guidedWaitMode { Button("Đặt lại từ đầu") { piano.resetGuidedProgress() }.font(.caption).buttonStyle(.bordered) }
        }.appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private func featuredSongsSection(useTwoCols: Bool) -> some View {
        let allItems = PianoExerciseSpec.catalog
        let filtered = songTierFilter == "ALL" ? allItems : allItems.filter { $0.tier.rawValue == songTierFilter }
        let cols = useTwoCols ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)] : [GridItem(.flexible())]
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tierChip(title: "Tất cả (\(allItems.count))", key: "ALL")
                    ForEach(PianoSongTier.allCases) { tier in tierChip(title: tier.rawValue, key: tier.rawValue) }
                }
            }
            LazyVGrid(columns: cols, spacing: 12) {
                ForEach(filtered) { song in
                    let isSelected = piano.selectedExercise.id == song.id
                    let hasLeftHand = song.steps.contains { !$0.leftHand.isEmpty }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(song.tier.rawValue).font(.caption2.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                                .background(AppllamaTokens.Semantic.surfaceSubtle).clipShape(Capsule(style: .continuous))
                            if hasLeftHand { Text("2 Tay + Trầm").font(.caption2.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent) }
                            Spacer()
                            Text("\(song.defaultBpm) BPM").font(.caption2).foregroundStyle(.secondary).appllamaTabular()
                        }
                        Text(song.title).font(.subheadline.weight(.semibold))
                        Text("\(song.composer) • \(song.steps.count) bước nhạc").font(.caption).foregroundStyle(.secondary)
                        Text(song.displayGuide).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                        HStack(spacing: 8) {
                            Button { piano.selectSong(song) } label: { Label(isSelected ? "Đang chọn" : "Tập bài này", systemImage: isSelected ? "checkmark.circle.fill" : "hand.tap").font(.caption.weight(.semibold)) }.buttonStyle(.borderedProminent)
                            Button { if piano.selectedExercise.id != song.id { piano.selectSong(song) }; piano.toggleSongDemo() } label: { Label(piano.isPlayingDemo && isSelected ? "Dừng mẫu" : "Nghe mẫu", systemImage: piano.isPlayingDemo && isSelected ? "stop.circle" : "play.circle").font(.caption.weight(.semibold)) }.buttonStyle(.bordered)
                        }
                    }.appllamaCard(padding: AppllamaTokens.Space.s12)
                }
            }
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
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Picker("Giai đoạn", selection: $phaseFilter) {
                Text("Tất cả (\(study.pianoLessons.count))").tag(0)
                ForEach(1...4, id: \.self) { g in Text("GĐ \(g)").tag(g) }
            }.pickerStyle(.segmented).onChange(of: phaseFilter) { _ in selectedLessonIdx = 0; AppllamaHaptics.selection() }
            if filtered.isEmpty { AppllamaSkeletonCard(rows: 3) }
            else {
                let lesson = filtered[idx]
                let done = study.progress.completedPianoDays.contains(lesson.day)
                VStack(alignment: .leading, spacing: 10) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Picker("Chọn bài", selection: $selectedLessonIdx) { ForEach(0..<filtered.count, id: \.self) { i in Text("Bài \(filtered[i].day): \(filtered[i].title)").tag(i) } }
                            Spacer()
                            Button { study.togglePianoLessonComplete(lesson.day) } label: { Label(done ? "Đã đạt" : "Đánh dấu đạt", systemImage: done ? "checkmark.circle.fill" : "circle").font(.caption.weight(.semibold)) }.buttonStyle(.borderedProminent).fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Picker("Chọn bài", selection: $selectedLessonIdx) { ForEach(0..<filtered.count, id: \.self) { i in Text("Bài \(filtered[i].day): \(filtered[i].title)").tag(i) } }
                            Button { study.togglePianoLessonComplete(lesson.day) } label: { Label(done ? "Đã đạt" : "Đánh dấu đạt", systemImage: done ? "checkmark.circle.fill" : "circle").font(.caption.weight(.semibold)) }.buttonStyle(.borderedProminent)
                        }
                    }
                    Text("Bài \(lesson.day) — \(lesson.title)").font(.headline)
                    Text(lesson.formulaSheet).font(.caption).appllamaSubPanel()
                    Button { piano.selectSong(PianoExerciseSpec.fromLesson(id: lesson.id, title: "Bài \(lesson.day): \(lesson.title)", tag: lesson.standardTag)); piano.toggleSongDemo() } label: {
                        Label("Đưa nốt bài giảng lên đàn giả lập & Nghe mẫu", systemImage: "music.quarternote.3")
                    }.buttonStyle(.bordered)
                    DisclosureGroup("Lý thuyết & Bài tập thực hành") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(lesson.theory).font(.subheadline).textSelection(.enabled)
                            Text(lesson.rubric).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
                        }.padding(.top, 6)
                    }
                }.appllamaCard()
            }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if piano.history.isEmpty {
                AppllamaEmptyStateCard(icon: "music.mic", title: "Chưa có bản thu nào", detail: "Chọn 1 bản nhạc hay ở trên, bấm Chờ ghi ở góc dưới và gõ phím đầu tiên.")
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

    private var usbAndAudioGuideSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Kết nối Đàn Yamaha P-45B & Loa / Tai nghe Bluetooth", systemImage: "cable.connector").font(.headline)
            Text("• Nghe tiếng gốc của đàn P-45B: Cắm cáp USB TO HOST vào iPad và chọn 'Âm thanh Đàn' — iPad không phát đè tiếng mà chỉ lún phím 1:1 theo tay đàn và truyền nhạc mẫu ra loa đàn.\n• Nghe qua Loa/Tai nghe Bluetooth: Chọn 'iPad / Bluetooth' rồi bấm 'Chọn loa / BT' ở góc phải thẻ Âm thanh.").font(.subheadline).foregroundStyle(.secondary)
            Button("Quét lại cổng USB MIDI & Thiết bị âm thanh") { midi.refreshSources(); piano.synth.refreshRouteInfo() }.buttonStyle(.borderedProminent)
        }.appllamaCard()
    }

    private var transportBottomBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppllamaTokens.Space.s12) { demoBtn; fallingBtn; bpmStepper; Spacer(minLength: 4); recordBtn }
            VStack(spacing: 8) { HStack(spacing: 8) { demoBtn; fallingBtn; Spacer(minLength: 4); recordBtn }; bpmStepper }
        }.padding(.horizontal, AppllamaTokens.Space.s12).padding(.vertical, 8).background(.ultraThinMaterial)
    }

    private var demoBtn: some View {
        Button { piano.toggleSongDemo() } label: { Label(piano.isPlayingDemo ? "Dừng mẫu" : "Nghe mẫu", systemImage: piano.isPlayingDemo ? "stop.circle.fill" : "play.circle.fill").font(.caption.weight(.semibold)) }.buttonStyle(.bordered).fixedSize()
    }
    private var fallingBtn: some View {
        Button { fallingCoverTarget = FallingNotesLaunchTarget(score: MusicXmlScoreParser.fromSimpleExercise(piano.selectedExercise), startMeasure: 1) } label: { Label("Thác nốt", systemImage: "sparkles.tv.fill").font(.caption.weight(.semibold)) }.buttonStyle(.bordered).fixedSize()
    }
    private var bpmStepper: some View {
        Stepper("\(piano.bpm) BPM", value: $piano.bpm, in: 40...180, step: 4).font(.caption.weight(.semibold)).appllamaTabular().fixedSize(horizontal: true, vertical: false)
    }
    @ViewBuilder private var recordBtn: some View {
        if !piano.armed { Button { piano.armRecording(freePlay: false) } label: { Label("Chờ ghi", systemImage: "record.circle").font(.caption.weight(.semibold)) }.buttonStyle(.borderedProminent).fixedSize() }
        else { Button { piano.finishTake(interrupted: false) } label: { Label("Chấm điểm", systemImage: "stop.fill").font(.caption.weight(.semibold)) }.buttonStyle(.borderedProminent).tint(AppllamaTokens.Semantic.danger).fixedSize() }
    }
}
