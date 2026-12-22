import SwiftUI

struct FiveLineStaffCardView: View {
    @ObservedObject var piano: PianoPracticeEngine

    var body: some View {
        let targets = Set(piano.selectedExercise.expectedChords.flatMap { $0 })
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(piano.selectedExercise.title, systemImage: "music.note.list")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(piano.selectedExercise.displayGuide)
                    .font(.caption).foregroundStyle(.secondary).appllamaTabular()
            }
            Canvas { ctx, size in
                let top: CGFloat = 14
                let gap: CGFloat = 11
                for line in 0..<5 {
                    let y = top + CGFloat(line) * gap
                    var p = Path()
                    p.move(to: CGPoint(x: 8, y: y))
                    p.addLine(to: CGPoint(x: size.width - 8, y: y))
                    ctx.stroke(p, with: .color(.secondary.opacity(0.35)), lineWidth: 1)
                }
                let seq = Array(piano.selectedExercise.expectedChords.flatMap { $0 }.prefix(12))
                for (i, note) in seq.enumerated() {
                    let x = 36 + CGFloat(i) * ((size.width - 64) / CGFloat(max(1, seq.count)))
                    let stepFromE4 = Int(note) - 64
                    let y = (top + 4 * gap) - CGFloat(stepFromE4) * (gap * 0.32)
                    let rect = CGRect(x: x - 6, y: min(size.height - 14, max(6, y)) - 4.5, width: 12, height: 9)
                    let active = piano.liveNotes.last == note
                    let fill = active
                        ? AppllamaTokens.Primitive.goldBrand
                        : (targets.contains(note) ? AppllamaTokens.Semantic.accent : .primary)
                    ctx.fill(Path(ellipseIn: rect), with: .color(fill))
                }
            }
            .frame(height: 78)
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }
}

struct TwoOctaveTouchKeyboardView: View {
    @ObservedObject var piano: PianoPracticeEngine
    private static let pitchNames = ["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"]

    var body: some View {
        let targets = Set(piano.selectedExercise.expectedChords.flatMap { $0 })
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(60..<84, id: \.self) { note in
                    let u8 = UInt8(note)
                    let isBlack = [1, 3, 6, 8, 10].contains(note % 12)
                    let isTarget = targets.contains(u8)
                    let name = Self.pitchNames[note % 12] + "\(note / 12 - 1)"
                    Button {
                        piano.handleVirtualTap(note: u8)
                    } label: {
                        VStack {
                            Spacer()
                            Text(name).font(.caption2.weight(.semibold)).appllamaTabular()
                        }
                        .padding(.bottom, 8)
                        .frame(width: isBlack ? 38 : 48, height: isBlack ? 76 : 112)
                        .background(isTarget ? AppllamaTokens.Primitive.goldBrand : (isBlack ? AppllamaTokens.Primitive.obsidian950 : Color.white))
                        .foregroundStyle(isTarget ? AppllamaTokens.Primitive.obsidian950 : (isBlack ? Color.white : AppllamaTokens.Primitive.obsidian950))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
                    }
                    .buttonStyle(AppllamaPressStyle())
                }
            }
            .padding(.vertical, 4)
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }
}

struct PianoAiReviewSheet: View {
    let take: PianoTakeRecord
    @ObservedObject var ai: IndependentAiClient
    @Environment(\.dismiss) private var dismiss
    @State private var extraQuestion: String = ""

    var body: some View {
        let report = take.makeShareReport(userQuestion: extraQuestion)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    Text(report).font(.caption).appllamaSubPanel().textSelection(.enabled)
                    TextField("Câu hỏi thêm cho Cún...", text: $extraQuestion).textFieldStyle(.roundedBorder)
                    HStack {
                        Button {
                            ai.evaluateStudyWork(
                                cacheKey: "piano-\(take.id)",
                                systemRole: "Bạn là giảng viên Piano cổ điển & đệm hát. Nhận xét ngắn gọn, ấm áp về độ khớp nốt và gợi ý bài luyện cổ tay 5 phút trên đàn Yamaha P-45B.",
                                userPrompt: report,
                                offlineFallback: "Gợi ý Offline: Tập chậm lại ở 52 BPM, thả lỏng cổ tay và đếm đều 4 phách trước khi tăng tốc.")
                        } label: { Label("Nhờ Cún nhận xét ngay", systemImage: "sparkles") }.buttonStyle(.borderedProminent)
                        ShareLink(item: report) { Label("Chia sẻ", systemImage: "square.and.arrow.up") }.buttonStyle(.bordered)
                    }
                    if !ai.latestFeedback.isEmpty {
                        Text(ai.latestFeedback).font(.subheadline).appllamaSubPanel().textSelection(.enabled)
                    }
                }
                .padding(AppllamaTokens.Space.s24)
            }
            .navigationTitle("Đánh giá phiên đàn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } } }
        }
    }
}
