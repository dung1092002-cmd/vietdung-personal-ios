import SwiftUI

/// Complete 60-Lesson Zero-to-Advanced Piano Academy Studio for iPad & iPhone
/// Fixes lesson selector squishing by dedicating a full-width Menu bar + separate fixedSize action buttons.
struct PianoAcademyMobileView: View {
    @EnvironmentObject var appState: MobileAppState
    @ObservedObject private var audio = MobileAudioEngine.shared

    @State private var phaseFilter: Int = 0
    @State private var selectedLessonId: String = "PIANO_D001"
    @State private var showPracticeGuide: Bool = false
    @State private var pressedKey: String = ""

    private let whiteNotes = ["C4", "D4", "E4", "F4", "G4", "A4", "B4", "C5", "D5", "E5", "F5", "G5", "A5", "B5"]
    private let blackNotes = ["C#4", "D#4", "", "F#4", "G#4", "A#4", "", "C#5", "D#5", "", "F#5", "G#5", "A#5", ""]

    private var allLessons: [SeedPianoLesson] { appState.seed?.pianoLessons ?? [] }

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
            // 1. Concise 4-Phase Filter Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    phaseChip("Tất cả (60)", 0)
                    phaseChip("GĐ 1: Cơ bản", 1)
                    phaseChip("GĐ 2: Hợp âm", 2)
                    phaseChip("GĐ 3: Đệm hát", 3)
                    phaseChip("GĐ 4: Nâng cao", 4)
                }
                .padding(.horizontal, 12)
            }

            if let lesson = currentLesson {
                // 2. Full-Width Lesson Selector Bar (Never wraps into an 8-line narrow column!)
                VStack(spacing: 6) {
                    Menu {
                        ForEach(filteredLessons) { item in
                            let mark = appState.vault.completedLessons.contains(item.id) ? "✓ " : ""
                            Button("\(mark)Bài \(item.day): \(item.title)") { selectedLessonId = item.id }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("Bài \(lesson.day): \(lesson.title)")
                                .font(.subheadline.bold())
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption.bold())
                                .foregroundColor(.blue)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(10)
                    }

                    HStack(spacing: 8) {
                        Button {
                            audio.playPianoNotes(targetNotes, noteMs: 400)
                        } label: {
                            Label("Nghe mẫu", systemImage: "pianokeys.inverse")
                                .font(.caption.bold()).lineLimit(1)
                        }
                        .buttonStyle(.borderedProminent).tint(.orange)
                        .fixedSize(horizontal: true, vertical: false)

                        let done = appState.vault.completedLessons.contains(lesson.id)
                        Button {
                            appState.toggleLessonCompleted(lesson.id)
                        } label: {
                            Label(done ? "Đã xong" : "Hoàn thành", systemImage: done ? "checkmark.circle.fill" : "circle")
                                .font(.caption.bold()).lineLimit(1)
                        }
                        .buttonStyle(.borderedProminent).tint(done ? .green : .blue)
                        .fixedSize(horizontal: true, vertical: false)

                        Spacer()
                    }
                }
                .padding(.horizontal, 12)

                // 3. Interactive Touch Piano Keyboard (C4..B5)
                pianoKeyboardCard

                // 4. Structured Card Lesson Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(lesson.phaseTitle ?? "Lộ trình Piano")
                                .font(.caption.bold()).foregroundColor(.orange)
                            Text("Bài \(lesson.day) — \(lesson.title)")
                                .font(.headline).fixedSize(horizontal: false, vertical: true)
                            Text("🎯 Mục tiêu: \(lesson.goal)")
                                .font(.subheadline).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground)).cornerRadius(14)

                        if let fs = lesson.formulaSheet, !fs.isEmpty {
                            Text("🎼 THẾ TAY & CẤU TRÚC NỐT TRỌNG TÂM:\n\(fs)")
                                .font(.system(.caption, design: .monospaced))
                                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.orange.opacity(0.14)).cornerRadius(12)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("📘 BÀI GIẢNG CHI TIẾT").font(.caption.bold()).foregroundColor(.blue)
                            Text(lesson.theory).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground)).cornerRadius(14)

                        if let pr = lesson.practicePrompt, !pr.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("⏱ BÀI TẬP THỰC HÀNH (15–20 PHÚT)").font(.caption.bold()).foregroundColor(.green)
                                Text(pr).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                                Button(showPracticeGuide ? "Ẩn hướng dẫn" : "Xem tiêu chí đạt chuẩn") {
                                    showPracticeGuide.toggle()
                                }
                                .buttonStyle(.bordered).font(.caption.bold())

                                if showPracticeGuide {
                                    Text("\(lesson.modelAnswer ?? "")\n\n\(lesson.rubric ?? "")")
                                        .font(.caption).foregroundColor(.green).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemBackground)).cornerRadius(14)
                        }
                    }
                    .padding(.horizontal, 12).padding(.bottom, 16)
                }
            } else {
                Spacer(); ProgressView("Đang nạp lộ trình 60 bài Piano..."); Spacer()
            }
        }
    }

    private var pianoKeyboardCard: some View {
        GeometryReader { geo in
            let keyW = max(22, (geo.size.width - 24) / CGFloat(whiteNotes.count))
            let keyH: CGFloat = 94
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
                        .buttonStyle(.plain).offset(x: bx, y: 0)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 98)
    }

    private func phaseChip(_ title: String, _ tag: Int) -> some View {
        Button {
            phaseFilter = tag
            if let first = filteredLessons.first { selectedLessonId = first.id }
        } label: {
            Text(title).font(.caption.bold()).lineLimit(1)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(phaseFilter == tag ? Color.blue : Color(.secondarySystemBackground))
                .foregroundColor(phaseFilter == tag ? .white : .primary).cornerRadius(10)
        }
        .buttonStyle(.plain).fixedSize(horizontal: true, vertical: false)
    }
}
