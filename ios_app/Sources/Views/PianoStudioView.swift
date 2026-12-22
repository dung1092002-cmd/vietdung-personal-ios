import SwiftUI

struct PianoStudioView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var phaseFilter: Int = 0
    @State private var selectedLessonIdx: Int = 0
    @State private var activeTab: Int = 0
    @State private var shareTakeItem: PianoTakeRecord?

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                midiStatusHeader
                Picker("Chế độ đàn", selection: $activeTab) {
                    Text("Giáo trình 60 bài").tag(0)
                    Text("Luyện & Lịch sử (\(piano.history.count))").tag(1)
                    Text("Cổng USB P-45B").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: activeTab) { _ in AppllamaHaptics.selection() }

                switch activeTab {
                case 0: lessonAndDeckView
                case 1: practiceAndHistoryView
                default: usbConnectionGuideView
                }
            }
            .appllamaReadableColumn(isRegular: isRegular, maxWidth: 980)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Piano P-45B")
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom) { transportBottomBar }
        .sheet(item: $shareTakeItem) { take in
            PianoAiReviewSheet(take: take, ai: ai)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var midiStatusHeader: some View {
        HStack(spacing: AppllamaTokens.Space.s12) {
            Image(systemName: midi.connectedSources.isEmpty ? "pianokeys.inverse" : "cable.connector.horizontal")
                .foregroundStyle(midi.connectedSources.isEmpty ? .secondary : AppllamaTokens.Semantic.positive)
            VStack(alignment: .leading, spacing: 2) {
                Text(midi.connectedSources.isEmpty
                     ? "Đàn cảm ứng 2 quãng tám (chưa cắm cáp USB)"
                     : "Yamaha USB MIDI: \(midi.connectedSources.joined(separator: ", "))")
                    .font(.subheadline.weight(.semibold))
                Text(midi.lastEventSummary).font(.caption).foregroundStyle(.secondary).appllamaTabular()
            }
            Spacer()
            Button { midi.refreshSources(); AppllamaHaptics.selection() } label: {
                Image(systemName: "arrow.clockwise")
            }.buttonStyle(.bordered)
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var lessonAndDeckView: some View {
        let filtered = phaseFilter == 0 ? study.pianoLessons : study.pianoLessons.filter { $0.phaseIndex == phaseFilter }
        let idx = min(max(0, selectedLessonIdx), max(0, filtered.count - 1))

        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
            Picker("Giai đoạn", selection: $phaseFilter) {
                Text("Tất cả (60)").tag(0)
                ForEach(1...4, id: \.self) { g in Text("GĐ \(g)").tag(g) }
            }
            .pickerStyle(.segmented)
            .onChange(of: phaseFilter) { _ in selectedLessonIdx = 0; AppllamaHaptics.selection() }

            if filtered.isEmpty {
                AppllamaSkeletonCard(rows: 4)
            } else {
                let lesson = filtered[idx]
                let done = study.progress.completedPianoDays.contains(lesson.day)

                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    HStack {
                        Picker("Chọn bài", selection: $selectedLessonIdx) {
                            ForEach(0..<filtered.count, id: \.self) { i in
                                Text("Bài \(filtered[i].day): \(filtered[i].title)").tag(i)
                            }
                        }
                        Spacer()
                        Button { study.togglePianoLessonComplete(lesson.day) } label: {
                            Label(done ? "Đã đạt" : "Đánh dấu đạt", systemImage: done ? "checkmark.circle.fill" : "circle")
                                .font(.caption.weight(.semibold))
                        }.buttonStyle(.borderedProminent).fixedSize()
                    }
                    Text(lesson.phaseTitle).font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                    Text("Bài \(lesson.day) — \(lesson.title)").font(.headline)
                    Label("Mục tiêu: \(lesson.goal)", systemImage: "scope").font(.subheadline.weight(.semibold))
                    Text(lesson.formulaSheet).font(.caption).appllamaSubPanel()

                    Button {
                        piano.selectedExercise = PianoExerciseSpec.fromLesson(id: lesson.id, title: "Bài \(lesson.day): \(lesson.title)", tag: lesson.standardTag)
                        piano.playExerciseDemo()
                    } label: {
                        Label("Nạp nốt bài này lên khuông nhạc & Nghe mẫu", systemImage: "music.quarternote.3")
                    }.buttonStyle(.bordered)
                }
                .appllamaCard()

                FiveLineStaffCardView(piano: piano)
                TwoOctaveTouchKeyboardView(piano: piano)

                DisclosureGroup("Bài giảng chi tiết & Tiêu chí tự kiểm tra") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lesson.theory).font(.subheadline).lineSpacing(3).textSelection(.enabled)
                        Divider()
                        Text(lesson.practicePrompt).font(.caption.weight(.semibold))
                        Text(lesson.rubric).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
                    }.padding(.top, 8)
                }
                .appllamaCard()
            }
        }
    }

    private var practiceAndHistoryView: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Picker("Bài luyện mẫu", selection: $piano.selectedExercise) {
                ForEach(PianoExerciseSpec.catalog) { ex in Text(ex.title).tag(ex) }
            }.appllamaCard()

            if piano.history.isEmpty {
                AppllamaEmptyStateCard(icon: "music.mic", title: "Chưa có lượt tập nào được lưu",
                                       detail: "Bấm Chờ ghi ở thanh điều khiển dưới đáy và gõ phím đàn đầu tiên.")
            } else {
                ForEach(piano.history) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.subheadline.weight(.semibold))
                            Text(item.freePlay ? "\(item.events.count) nốt tự do • \(item.bpm) BPM" : "Khớp \(item.matchedCount)/\(max(1, item.denominator)) • \(item.bpm) BPM")
                                .font(.caption).foregroundStyle(.secondary).appllamaTabular()
                        }
                        Spacer()
                        Button { shareTakeItem = item } label: { Label("Hỏi Cún", systemImage: "sparkles") }
                            .font(.caption).buttonStyle(.bordered)
                    }
                    .appllamaCard(padding: AppllamaTokens.Space.s12)
                    .contextMenu {
                        Button { shareTakeItem = item } label: { Label("Nhờ AI Cún nhận xét", systemImage: "sparkles") }
                        Button(role: .destructive) { piano.deleteTake(item) } label: { Label("Xóa lượt tập", systemImage: "trash") }
                    }
                }
            }
        }
    }

    private var usbConnectionGuideView: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Kết nối trực tiếp Yamaha P-45B qua cổng USB TO HOST", systemImage: "cable.connector").font(.headline)
            Text("• iPad cổng USB-C: cắm cáp máy in USB-B sang USB-C trực tiếp vào cổng USB TO HOST sau lưng đàn.\n• iPhone / iPad cổng Lightning: dùng Apple Lightning to USB Camera Adapter.\n• Tín hiệu CoreMIDI truyền thời gian thực với độ trễ < 3 ms, hoàn toàn không cần mạng Wi-Fi.")
                .font(.subheadline).foregroundStyle(.secondary)
            Button("Quét lại thiết bị USB MIDI") { midi.refreshSources() }.buttonStyle(.borderedProminent)
        }
        .appllamaCard()
    }

    private var transportBottomBar: some View {
        HStack(spacing: AppllamaTokens.Space.s12) {
            Button { piano.playExerciseDemo() } label: { Label("Nghe mẫu", systemImage: "speaker.wave.2.fill") }
                .buttonStyle(.bordered).fixedSize()
            Stepper("\(piano.bpm) BPM", value: $piano.bpm, in: 40...180, step: 4)
                .font(.caption.weight(.semibold)).appllamaTabular()
            Spacer(minLength: 4)
            if !piano.armed {
                Button { piano.armRecording(freePlay: false) } label: { Label("Chờ ghi", systemImage: "record.circle") }
                    .buttonStyle(.borderedProminent).fixedSize()
            } else {
                Button { piano.finishTake(interrupted: false) } label: { Label("Dừng", systemImage: "stop.fill") }
                    .buttonStyle(.borderedProminent).tint(AppllamaTokens.Semantic.danger).fixedSize()
            }
        }
        .padding(.horizontal, AppllamaTokens.Space.s16)
        .padding(.vertical, AppllamaTokens.Space.s12)
        .background(.ultraThinMaterial)
    }
}
