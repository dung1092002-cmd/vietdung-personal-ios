import SwiftUI

/// Complete 60-Lesson Zero-to-Advanced Piano Academy Studio for iPad & iPhone
/// with 4-Stage Roadmap Filter, Interactive Sounding 2-Octave Piano Keyboard, Quizzes & Daily Practice Routine.
struct PianoAcademyMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared

    @State private var phaseFilter: Int = 0 // 0=All, 1..4=Stage 1..4
    @State private var selectedLessonId: String = "PIANO_D001"
    @State private var showPracticeGuide: Bool = false
    @State private var pressedKey: String = ""

    private let whiteNotes = ["C4", "D4", "E4", "F4", "G4", "A4", "B4", "C5", "D5", "E5", "F5", "G5", "A5", "B5"]
    private let blackNotes = ["C#4", "D#4", "", "F#4", "G#4", "A#4", "", "C#5", "D#5", "", "F#5", "G#5", "A#5", ""]

    private var allLessons: [SeedPianoLesson] {
        appState.seed?.pianoLessons ?? []
    }

    private var filteredLessons: [SeedPianoLesson] {
        if phaseFilter == 0 { return allLessons }
        return allLessons.filter { ($0.phaseIndex ?? 1) == phaseFilter }
    }

    private var currentLesson: SeedPianoLesson? {
        filteredLessons.first(where: { $0.id == selectedLessonId }) ?? filteredLessons.first
    }

    private var targetNotes: [String] {
        guard let raw = currentLesson?.standardTag else { return [] }
        return raw.split(whereSeparator: { $0 == " " || $0 == "," })
            .map { MobileAudioEngine.normalizeNote(String($0)) }
    }

    var body: some View {
        VStack(spacing: 8) {
            // 1. 4-Phase Progressive Roadmap Filter
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    phaseChip("Tất cả (60)", 0)
                    phaseChip("GĐ 1: Nhập môn 0", 1)
                    phaseChip("GĐ 2: Ngón & Hợp âm", 2)
                    phaseChip("GĐ 3: Đệm hát Pop", 3)
                    phaseChip("GĐ 4: Solo & Jazz", 4)
                }
                .padding(.horizontal, 12)
            }

            if let lesson = currentLesson {
                // 2. Lesson Selector & Completion Header
                HStack {
                    Picker("Chọn bài Piano", selection: $selectedLessonId) {
                        ForEach(filteredLessons) { item in
                            let mark = appState.vault.completedLessons.contains(item.id) ? "✓ " : ""
                            Text("\(mark)Bài \(item.day): \(item.title)").tag(item.id)
                        }
                    }
                    .pickerStyle(.menu)

                    Spacer()

                    Button {
                        audio.playPianoNotes(targetNotes, noteMs: 400)
                    } label: {
                        Label("Nghe mẫu", systemImage: "pianokeys.inverse")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)

                    let done = appState.vault.completedLessons.contains(lesson.id)
                    Button(done ? "✓ Xong" : "Hoàn thành") {
                        appState.toggleLessonCompleted(lesson.id)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(done ? .green : .blue)
                    .font(.caption)
                }
                .padding(.horizontal, 12)

                // 3. Interactive Touch Piano Keyboard (C4..B5)
                pianoKeyboardCard

                // 4. Structured Card Lesson Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(lesson.phaseTitle ?? "Lộ trình Piano")
                                .font(.caption.bold())
                                .foregroundColor(.orange)
                            Text("Bài \(lesson.day) — \(lesson.title)")
                                .font(.headline)
                            Text("🎯 Mục tiêu: \(lesson.goal)")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(14)

                        if let fs = lesson.formulaSheet, !fs.isEmpty {
                            Text("🎼 THẾ TAY & CẤU TRÚC NỐT TRỌNG TÂM:\n\(fs)")
                                .font(.system(.caption, design: .monospaced))
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.orange.opacity(0.14))
                                .cornerRadius(12)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("📘 BÀI GIẢNG CHI TIẾT")
                                .font(.caption.bold()).foregroundColor(.blue)
                            Text(lesson.theory)
                                .font(.subheadline)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(14)

                        if let pr = lesson.practicePrompt, !pr.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("⏱ BÀI TẬP THỰC HÀNH TRÊN ĐÀN (15–20 PHÚT)")
                                    .font(.caption.bold()).foregroundColor(.green)
                                Text(pr).font(.subheadline.bold())
                                Button(showPracticeGuide ? "Ẩn Hướng Dẫn Tự Kiểm Tra" : "Xem Hướng Dẫn & Tiêu Chí Đạt Chuẩn") {
                                    showPracticeGuide.toggle()
                                }
                                .buttonStyle(.bordered)
                                .font(.caption)

                                if showPracticeGuide {
                                    Text("\(lesson.modelAnswer ?? "")\n\n\(lesson.rubric ?? "")")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(14)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
                }
            } else {
                Spacer(); ProgressView("Đang nạp lộ trình 60 bài Piano..."); Spacer()
            }
        }
    }

    private var pianoKeyboardCard: some View {
        GeometryReader { geo in
            let keyW = max(22, (geo.size.width - 24) / CGFloat(whiteNotes.count))
            let keyH: CGFloat = 96
            let targetSet = Set(targetNotes)

            ZStack(alignment: .topLeading) {
                HStack(spacing: 1) {
                    ForEach(whiteNotes, id: \.self) { note in
                        let isHit = (pressedKey == note)
                        let isTarget = targetSet.contains(note)
                        Button {
                            pressedKey = note
                            audio.playPianoNotes([note], noteMs: 500)
                        } label: {
                            VStack {
                                Spacer()
                                Text(note)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor((isHit || isTarget) ? .white : .black)
                                    .padding(.bottom, 4)
                            }
                            .frame(width: keyW - 1, height: keyH)
                            .background(isHit ? Color.blue : (isTarget ? Color.orange : Color.white))
                            .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ForEach(0..<blackNotes.count, id: \.self) { i in
                    let bNote = blackNotes[i]
                    if !bNote.isEmpty {
                        let bw = keyW * 0.62
                        let bx = CGFloat(i + 1) * keyW - (bw * 0.5)
                        let isTarget = targetSet.contains(bNote)
                        Button {
                            pressedKey = bNote
                            audio.playPianoNotes([bNote], noteMs: 500)
                        } label: {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(isTarget ? Color.orange : Color.black)
                                .frame(width: bw, height: keyH * 0.58)
                        }
                        .buttonStyle(.plain)
                        .offset(x: bx, y: 0)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 102)
    }

    private func phaseChip(_ title: String, _ tag: Int) -> some View {
        Button {
            phaseFilter = tag
            if let first = filteredLessons.first { selectedLessonId = first.id }
        } label: {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(phaseFilter == tag ? Color.blue : Color(.secondarySystemBackground))
                .foregroundColor(phaseFilter == tag ? .white : .primary)
                .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}
