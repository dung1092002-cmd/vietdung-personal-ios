import SwiftUI

/// VietDungHub Card-Studio Learning Hub for iPad & iPhone:
/// 1) Tiếng Anh Mỗi Ngày: Full Vocabulary List with Detailed Explanations + Multi-Speed Voice (0.8x/1.0x/1.15x) + Flashcard SRS
/// 2) Học Piano (Zero -> Nâng Cao • 60 Bài 4 Giai Đoạn + Đàn Piano Ảo Âm Thanh Thật)
/// 3) Từ Điển Cambridge 51.177 Từ Offline (kèm nút Phát Âm trên từng từ)
/// 4) 36+ Bài Báo Khoa Học Song Ngữ 2 Cột (kèm nút Đọc Đoạn Tiếng Anh)
struct LearningAcademyMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var space: Int = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mục học tập", selection: $space) {
                    Text("🇬🇧 Tiếng Anh").tag(0)
                    Text("🎹 Học Piano").tag(1)
                    Text("📖 Từ Điển 51K").tag(2)
                    Text("🔬 Bài Báo 2 Cột").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                switch space {
                case 0: DailyEnglishStudioSubView()
                case 1: PianoAcademyMobileView()
                case 2: CambridgeOfflineSubView()
                default: BilingualPapersSubView()
                }
            }
            .navigationTitle("Học Tập (Tiếng Anh • Piano)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Tốc độ 0.8x (Chậm rõ)") { audio.speechRate = 0.38 }
                        Button("Tốc độ 1.0x (Chuẩn)") { audio.speechRate = 0.48 }
                        Button("Tốc độ 1.15x (Nhanh)") { audio.speechRate = 0.56 }
                        if audio.isSpeaking {
                            Button("⏹ Dừng đọc ngay", role: .destructive) { audio.stopAudio() }
                        }
                    } label: {
                        Label("Giọng đọc", systemImage: audio.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2")
                    }
                }
            }
        }
    }
}

private struct DailyEnglishStudioSubView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared
    @State private var mode: Int = 0 // 0 = Full Detailed Vocabulary List (Default!), 1 = Flashcard SRS
    @State private var cardIdx: Int = 0
    @State private var flipped: Bool = false

    private var words: [SeedVocabWord] {
        appState.seed?.vocabDays.first(where: { $0.day == appState.currentVocabDay })?.words ?? []
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Stepper("Ngày \(appState.currentVocabDay)/90", value: $appState.currentVocabDay, in: 1...90)
                    .onChange(of: appState.currentVocabDay) { _ in cardIdx = 0; flipped = false }
                Spacer()
                Button {
                    let allText = words.map { "\($0.term). \($0.exampleEn)" }.joined(separator: " ")
                    audio.speakEnglish(allText)
                } label: {
                    Label("Đọc hết", systemImage: "speaker.wave.2.circle.fill")
                        .font(.caption.bold())
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 12)

            Picker("Chế độ học từ", selection: $mode) {
                Text("📋 Danh Sách Từ & Giải Thích Chi Tiết (\(words.count))").tag(0)
                Text("🗂 Lật Thẻ Flashcard SRS").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12)

            if words.isEmpty {
                Spacer(); ProgressView("Đang nạp từ vựng trong ngày..."); Spacer()
            } else if mode == 0 {
                // FULL DAILY VOCABULARY LIST WITH DETAILED EXPLANATIONS
                List {
                    ForEach(Array(words.enumerated()), id: \.element.term) { index, w in
                        let done = appState.vault.masteredTerms.contains(w.term.lowercased())
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("#\(index + 1). \(w.term)")
                                    .font(.headline)
                                if let ipa = w.ipa, !ipa.isEmpty {
                                    Text(ipa).font(.subheadline).foregroundColor(.blue)
                                }
                                if let cefr = w.cefr, !cefr.isEmpty {
                                    Text(cefr).font(.caption2.bold())
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2)).cornerRadius(5)
                                }
                                Spacer()
                                Button {
                                    audio.speakEnglish("\(w.term). \(w.exampleEn)")
                                } label: {
                                    Label("Nghe", systemImage: "speaker.wave.2.fill").font(.caption.bold())
                                }
                                .buttonStyle(.borderedProminent)

                                Button(done ? "✓" : "○") {
                                    appState.toggleVocabMastered(w.term)
                                }
                                .buttonStyle(.bordered)
                                .tint(done ? .green : .secondary)
                            }

                            Text("• Giải thích chi tiết: \(w.detailedExplanation ?? w.meaningVi)")
                                .font(.subheadline)
                                .foregroundColor(.primary)

                            if !w.exampleEn.isEmpty {
                                Text("• Ví dụ: \(w.exampleEn)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            if let vi = w.exampleVi, !vi.isEmpty {
                                Text("  → \(vi)")
                                    .font(.caption)
                                    .foregroundColor(.green)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.plain)
            } else {
                // FLASHCARD SRS MODE
                let w = words[min(cardIdx, words.count - 1)]
                let done = appState.vault.masteredTerms.contains(w.term.lowercased())
                VStack(spacing: 12) {
                    Text("Thẻ \(min(cardIdx, words.count - 1) + 1)/\(words.count) • \(w.pos ?? "") • \(w.cefr ?? "")")
                        .font(.caption.bold()).foregroundColor(.secondary)
                    Text(w.term).font(.system(size: 32, weight: .bold))
                    if let ipa = w.ipa { Text(ipa).font(.title3).foregroundColor(.blue) }
                    Button { audio.speakEnglish(w.term) } label: { Label("Nghe Phát Âm Chuẩn", systemImage: "speaker.wave.2.fill") }
                        .buttonStyle(.borderedProminent)
                    if flipped {
                        Divider()
                        Text(w.detailedExplanation ?? w.meaningVi).font(.subheadline.bold()).foregroundColor(.green).multilineTextAlignment(.center)
                        Text(w.exampleEn).font(.caption).multilineTextAlignment(.center)
                    } else {
                        Text("Chạm vào thẻ để xem giải thích chi tiết").font(.caption).foregroundColor(.secondary).padding(.top, 8)
                    }
                }
                .padding(20).frame(maxWidth: 620, minHeight: 250)
                .background(Color(.secondarySystemBackground)).cornerRadius(16)
                .onTapGesture { withAnimation { flipped.toggle() } }
                .padding(.horizontal)

                HStack(spacing: 12) {
                    Button("« Trước") { cardIdx = max(0, cardIdx - 1); flipped = false }.buttonStyle(.bordered)
                    Button(done ? "↺ Ôn lại" : "✓ Đã thuộc") {
                        appState.toggleVocabMastered(w.term)
                        cardIdx = (cardIdx + 1) % words.count; flipped = false
                    }.buttonStyle(.borderedProminent).tint(done ? .orange : .green)
                    Button("Tiếp »") { cardIdx = (cardIdx + 1) % words.count; flipped = false }.buttonStyle(.bordered)
                }
                Spacer()
            }
        }
    }
}
