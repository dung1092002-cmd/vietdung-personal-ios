import AVFoundation
import SwiftUI

struct LearningAcademyMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @State private var space: Int = 0 // 0=English Oxford, 1=Cambridge 51K, 2=Papers 2-Col, 3=Mechanical & Mold
    @State private var synth = AVSpeechSynthesizer()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Không gian học", selection: $space) {
                    Text("Tiếng Anh").tag(0)
                    Text("Từ Điển 51K").tag(1)
                    Text("Bài Báo 2 Cột").tag(2)
                    Text("Cơ Khí & Khuôn").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                switch space {
                case 0: OxfordFlashcardSubView(speak: speak)
                case 1: CambridgeOfflineSubView(speak: speak)
                case 2: BilingualPapersSubView(speak: speak)
                default: MechanicalAndMoldSubView()
                }
            }
            .navigationTitle("Học Tập (Anh • Cơ Khí • Khuôn)")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func speak(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-GB") ?? AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.48
        synth.speak(u)
    }
}

private struct OxfordFlashcardSubView: View {
    @EnvironmentObject var appState: MobileAppState
    let speak: (String) -> Void
    @State private var idx: Int = 0
    @State private var flipped: Bool = false

    private var words: [SeedVocabWord] {
        appState.seed?.vocabDays.first(where: { $0.day == appState.currentVocabDay })?.words ?? []
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Stepper("Ngày \(appState.currentVocabDay)/90", value: $appState.currentVocabDay, in: 1...90)
                    .onChange(of: appState.currentVocabDay) { _ in idx = 0; flipped = false }
                Spacer()
                Text("Đã thuộc: \(appState.vault.masteredTerms.count)")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundColor(.green)
            }
            .padding(.horizontal)

            if words.isEmpty {
                Spacer(); ProgressView("Đang nạp từ vựng Oxford..."); Spacer()
            } else {
                let w = words[min(idx, words.count - 1)]
                let done = appState.vault.masteredTerms.contains(w.term.lowercased())

                VStack(spacing: 12) {
                    Text("Thẻ \(min(idx, words.count - 1) + 1)/\(words.count) • \(w.pos ?? "") • \(w.cefr ?? "") \(done ? "✓ ĐÃ THUỘC" : "")")
                        .font(.caption.bold()).foregroundColor(done ? .green : .secondary)
                    Text(w.term).font(.system(size: 32, weight: .bold))
                    if let ipa = w.ipa { Text(ipa).font(.title3).foregroundColor(.cyan) }
                    Button { speak(w.term) } label: { Label("Phát âm chuẩn", systemImage: "speaker.wave.2.fill") }
                        .buttonStyle(.borderedProminent)
                    if flipped {
                        Divider()
                        Text(w.meaningVi).font(.title3.bold()).foregroundColor(.green).multilineTextAlignment(.center)
                        Text(w.exampleEn).font(.subheadline).multilineTextAlignment(.center)
                        if let vi = w.exampleVi { Text(vi).font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center) }
                    } else {
                        Text("Chạm vào thẻ để lật xem nghĩa & ví dụ").font(.caption).foregroundColor(.secondary).padding(.top, 8)
                    }
                }
                .padding(22)
                .frame(maxWidth: 620, minHeight: 260)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(16)
                .onTapGesture { withAnimation { flipped.toggle() } }
                .padding(.horizontal)

                HStack(spacing: 12) {
                    Button("« Trước") { idx = max(0, idx - 1); flipped = false }.buttonStyle(.bordered)
                    Button(done ? "↺ Ôn lại" : "✓ Đã thuộc") {
                        appState.toggleVocabMastered(w.term)
                        idx = (idx + 1) % words.count; flipped = false
                    }.buttonStyle(.borderedProminent).tint(done ? .orange : .green)
                    Button("Tiếp »") { idx = (idx + 1) % words.count; flipped = false }.buttonStyle(.bordered)
                }
                Spacer()
            }
        }
    }
}

private struct CambridgeOfflineSubView: View {
    let speak: (String) -> Void
    @State private var query: String = "precision"
    @State private var hits: [MobileDictEntry] = []

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Tra 51.177 từ Cambridge Offline...", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: query) { q in hits = OfflineDictionaryEngine.shared.search(q, limit: 25) }
                Button { if let f = hits.first { speak(f.headword) } } label: { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)
            .onAppear { hits = OfflineDictionaryEngine.shared.search(query, limit: 25) }

            List(hits, id: \.headword) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.headword).font(.headline)
                        Text(item.ipa).font(.subheadline).foregroundColor(.cyan)
                        Spacer()
                        Text(item.cefr).font(.caption.bold()).padding(.horizontal, 6).background(Color.blue.opacity(0.15)).cornerRadius(4)
                    }
                    ForEach(item.senses.prefix(2)) { s in
                        Text("• \(s.meaningVi)").font(.subheadline).foregroundColor(.green)
                        if !s.exampleEn.isEmpty { Text("  \(s.exampleEn)").font(.caption).foregroundColor(.secondary) }
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}

private struct BilingualPapersSubView: View {
    @EnvironmentObject var appState: MobileAppState
    let speak: (String) -> Void
    @State private var selected: Int = 0
    private var papers: [SeedPaperItem] { appState.seed?.papers ?? [] }

    var body: some View {
        if papers.isEmpty { ProgressView() } else {
            let p = papers[min(selected, papers.count - 1)]
            VStack(spacing: 6) {
                Picker("Bài báo", selection: $selected) {
                    ForEach(0..<papers.count, id: \.self) { i in
                        Text(papers[i].titleVi.isEmpty ? papers[i].titleEn : papers[i].titleVi).tag(i)
                    }
                }.pickerStyle(.menu).padding(.horizontal)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(0..<min(p.paragraphsEn.count, p.paragraphsVi.count), id: \.self) { i in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(p.paragraphsEn[i]).font(.subheadline)
                                Divider()
                                Text(p.paragraphsVi[i]).font(.subheadline).foregroundColor(.secondary)
                            }
                            .padding(12).background(Color(.secondarySystemBackground)).cornerRadius(10)
                        }
                    }.padding(.horizontal)
                }
            }
        }
    }
}

private struct MechanicalAndMoldSubView: View {
    @EnvironmentObject var appState: MobileAppState
    @State private var isMold: Bool = false
    @State private var lessonIdx: Int = 0
    @State private var showSolution: Bool = false

    private var lessons: [SeedEngLesson] {
        isMold ? (appState.seed?.moldLessons ?? []) : (appState.seed?.machineLessons ?? [])
    }

    var body: some View {
        VStack(spacing: 8) {
            Picker("Chuyên ngành", selection: $isMold) {
                Text("⚙ Thiết Kế Cơ Khí & JIG (30)").tag(false)
                Text("🔩 Thiết Kế Khuôn (30)").tag(true)
            }
            .pickerStyle(.segmented).padding(.horizontal)
            .onChange(of: isMold) { _ in lessonIdx = 0; showSolution = false }

            if let l = lessons.isEmpty ? nil : lessons[min(lessonIdx, lessons.count - 1)] {
                HStack {
                    Picker("Chuyên đề", selection: $lessonIdx) {
                        ForEach(0..<lessons.count, id: \.self) { i in
                            Text("Bài \(lessons[i].day): \(lessons[i].title)").tag(i)
                        }
                    }.pickerStyle(.menu)
                    Spacer()
                    let done = appState.vault.completedLessons.contains(l.id)
                    Button(done ? "✓ Đã xong" : "Hoàn thành") { appState.toggleLessonCompleted(l.id) }
                        .buttonStyle(.borderedProminent).tint(done ? .green : .blue).font(.caption)
                }.padding(.horizontal)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let f = l.formulaSheet, !f.isEmpty {
                            Text("📐 BẢNG CÔNG THỨC KỸ THUẬT:\n\(f)")
                                .font(.system(.caption, design: .monospaced))
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.blue.opacity(0.12)).cornerRadius(10)
                        }
                        Text(l.theory).font(.subheadline)
                        if let pr = l.practicePrompt, !pr.isEmpty {
                            Divider()
                            Text("🛠 BÀI TOÁN THIẾT KẾ THỰC TẾ:\n\(pr)").font(.subheadline.bold())
                            Button(showSolution ? "Ẩn Lời Giải Mẫu" : "Xem Lời Giải Mẫu & Rubric Offline") { showSolution.toggle() }
                                .buttonStyle(.bordered)
                            if showSolution {
                                Text("\(l.modelAnswer ?? "")\n\n\(l.rubric ?? "")").font(.caption).foregroundColor(.green)
                            }
                        }
                    }.padding()
                }
            }
        }
    }
}
