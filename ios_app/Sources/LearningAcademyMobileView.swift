import SwiftUI

/// Universal iPhone & iPad Learning Hub (Zero Truncation • 360-Day English + 60-Lesson Piano + 51K Dict + 39 Papers)
struct LearningAcademyMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var space: Int = 0

    private let tabs: [(Int, String)] = [(0, "🇬🇧 Anh Ngữ"), (1, "🎹 Piano"), (2, "📖 Từ Điển"), (3, "🔬 Bài Báo")]

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(tabs, id: \.0) { idx, title in
                        Button { space = idx } label: {
                            Text(title)
                                .font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.82)
                                .frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(space == idx ? Color.blue : Color(.secondarySystemBackground))
                                .foregroundColor(space == idx ? .white : .primary)
                                .cornerRadius(9)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.top, 4)

                switch space {
                case 0: DailyEnglishStudioSubView()
                case 1: PianoAcademyMobileView()
                case 2: CambridgeOfflineSubView()
                default: BilingualPapersSubView()
                }
            }
            .navigationTitle("Học Tập")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Tốc độ 0.8x (Chậm rõ)") { audio.speechRate = 0.38 }
                        Button("Tốc độ 1.0x (Chuẩn)") { audio.speechRate = 0.48 }
                        Button("Tốc độ 1.15x (Nhanh)") { audio.speechRate = 0.56 }
                        if audio.isSpeaking { Button("⏹ Dừng đọc", role: .destructive) { audio.stopAudio() } }
                    } label: {
                        Image(systemName: audio.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                    }
                }
            }
        }
    }
}

private struct DailyEnglishStudioSubView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var mode: Int = 0 // 0=Từ Vựng, 1=Bài Học, 2=Thẻ Từ, 3=Bài Tập
    @State private var cardIdx: Int = 0
    @State private var flipped: Bool = false

    private var maxDay: Int { max(90, appState.seed?.vocabDays.count ?? 360) }
    private var words: [SeedVocabWord] {
        appState.seed?.vocabDays.first(where: { $0.day == appState.currentVocabDay })?.words ?? []
    }
    private var currentLesson: SeedEnglishLesson? {
        appState.seed?.englishLessons?.first(where: { $0.day == appState.currentVocabDay })
    }
    private let subModes: [(Int, String)] = [(0, "Từ Vựng"), (1, "Bài Học"), (2, "Thẻ Từ"), (3, "Bài Tập")]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    Button("GĐ 1: Ngày 1 (Mất gốc → A1)") { appState.currentVocabDay = 1 }
                    Button("GĐ 2: Ngày 76 (Nền tảng A2–B1)") { appState.currentVocabDay = min(maxDay, 76) }
                    Button("GĐ 3: Ngày 181 (Tăng tốc B2)") { appState.currentVocabDay = min(maxDay, 181) }
                    Button("GĐ 4: Ngày 271 (Đích IELTS 7.0)") { appState.currentVocabDay = min(maxDay, 271) }
                } label: {
                    HStack(spacing: 4) {
                        Text("Ngày \(appState.currentVocabDay)/\(maxDay)").font(.subheadline.bold().monospacedDigit()).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color(.secondarySystemBackground)).cornerRadius(8)
                }
                .fixedSize(horizontal: true, vertical: false)

                HStack(spacing: 4) {
                    Button { appState.currentVocabDay = max(1, appState.currentVocabDay - 1); cardIdx = 0; flipped = false } label: {
                        Image(systemName: "minus").frame(width: 26, height: 26)
                    }.buttonStyle(.bordered)
                    Button { appState.currentVocabDay = min(maxDay, appState.currentVocabDay + 1); cardIdx = 0; flipped = false } label: {
                        Image(systemName: "plus").frame(width: 26, height: 26)
                    }.buttonStyle(.bordered)
                }
                Spacer(minLength: 4)
                Button {
                    audio.speakEnglish(words.map { "\($0.term). \($0.exampleEn)" }.joined(separator: " "))
                } label: {
                    Label("Đọc hết", systemImage: "speaker.wave.2.fill").font(.caption.bold()).lineLimit(1)
                }
                .buttonStyle(.borderedProminent).fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)

            HStack(spacing: 6) {
                ForEach(subModes, id: \.0) { idx, label in
                    Button { mode = idx } label: {
                        Text(label).font(.caption.bold()).lineLimit(1).frame(maxWidth: .infinity).padding(.vertical, 6)
                            .background(mode == idx ? Color.indigo : Color(.tertiarySystemBackground))
                            .foregroundColor(mode == idx ? .white : .primary).cornerRadius(8)
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)

            if words.isEmpty && currentLesson == nil {
                Spacer(); ProgressView("Đang nạp bài học tiếng Anh..."); Spacer()
            } else if mode == 0 { vocabListStage }
            else if mode == 1, let les = currentLesson { EnglishLessonLectureSubView(lesson: les) }
            else if mode == 2, !words.isEmpty { flashcardStage }
            else if let les = currentLesson { EnglishQuizAndPracticeSubView(lesson: les) }
            else { vocabListStage }
        }
    }

    private var vocabListStage: some View {
        List {
            ForEach(Array(words.enumerated()), id: \.element.term) { index, w in
                let done = appState.vault.masteredTerms.contains(w.term.lowercased())
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("#\(index + 1). \(w.term)").font(.headline).lineLimit(1)
                                if let cefr = w.cefr, !cefr.isEmpty {
                                    Text(cefr).font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2)).cornerRadius(5).fixedSize()
                                }
                            }
                            if let ipa = w.ipa, !ipa.isEmpty {
                                Text("\(ipa) • \(w.pos ?? "vocab")").font(.caption).foregroundColor(.blue).lineLimit(1)
                            }
                        }
                        Spacer(minLength: 6)
                        Button { audio.speakEnglish("\(w.term). \(w.exampleEn)") } label: {
                            Label("Nghe", systemImage: "speaker.wave.2.fill").font(.caption.bold()).lineLimit(1)
                        }
                        .buttonStyle(.borderedProminent).fixedSize(horizontal: true, vertical: false)

                        Button(done ? "✓" : "○") { appState.toggleVocabMastered(w.term) }
                            .buttonStyle(.bordered).tint(done ? .green : .secondary)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    Text("• Nghĩa & Giải thích: \(cleanExplanation(w.detailedExplanation ?? w.meaningVi))")
                        .font(.subheadline).foregroundColor(.primary).fixedSize(horizontal: false, vertical: true)
                    if !w.exampleEn.isEmpty {
                        Text("• Ví dụ: \(w.exampleEn)").font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    if let vi = w.exampleVi, !vi.isEmpty {
                        Text("  → \(vi)").font(.caption).foregroundColor(.green).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.plain)
    }

    private var flashcardStage: some View {
        let w = words[min(cardIdx, words.count - 1)]
        let done = appState.vault.masteredTerms.contains(w.term.lowercased())
        return VStack(spacing: 12) {
            VStack(spacing: 10) {
                Text("Thẻ \(min(cardIdx, words.count - 1) + 1)/\(words.count) • \(w.pos ?? "") • \(w.cefr ?? "")")
                    .font(.caption.bold()).foregroundColor(.secondary)
                Text(w.term).font(.system(size: 30, weight: .bold))
                if let ipa = w.ipa { Text(ipa).font(.title3).foregroundColor(.blue) }
                Button { audio.speakEnglish(w.term) } label: {
                    Label("Nghe phát âm", systemImage: "speaker.wave.2.fill").lineLimit(1)
                }.buttonStyle(.borderedProminent).fixedSize(horizontal: true, vertical: false)

                if flipped {
                    Divider()
                    Text(cleanExplanation(w.detailedExplanation ?? w.meaningVi))
                        .font(.subheadline.bold()).foregroundColor(.green).multilineTextAlignment(.center)
                    Text(w.exampleEn).font(.caption).multilineTextAlignment(.center)
                } else {
                    Text("Chạm vào thẻ để lật xem nghĩa & ví dụ").font(.caption).foregroundColor(.secondary).padding(.top, 6)
                }
            }
            .padding(18).frame(maxWidth: 620, minHeight: 230)
            .background(Color(.secondarySystemBackground)).cornerRadius(16)
            .onTapGesture { withAnimation { flipped.toggle() } }.padding(.horizontal, 12)

            HStack(spacing: 10) {
                Button("« Trước") { cardIdx = max(0, cardIdx - 1); flipped = false }.buttonStyle(.bordered).fixedSize()
                Button(done ? "↺ Ôn lại" : "✓ Đã thuộc") {
                    appState.toggleVocabMastered(w.term); cardIdx = (cardIdx + 1) % words.count; flipped = false
                }.buttonStyle(.borderedProminent).tint(done ? .orange : .green).fixedSize()
                Button("Tiếp »") { cardIdx = (cardIdx + 1) % words.count; flipped = false }.buttonStyle(.bordered).fixedSize()
            }
            Spacer()
        }
    }

    private func cleanExplanation(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "‖", with: "||")
        if let r = s.range(of: "||") { s = String(s[..<r.lowerBound]) }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
