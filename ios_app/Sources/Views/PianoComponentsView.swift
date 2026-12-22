import SwiftUI
#if canImport(AVKit)
import AVKit
#endif

#if canImport(AVKit) && canImport(UIKit)
struct SystemAudioRoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = false
        picker.tintColor = UIColor.label
        picker.activeTintColor = UIColor.systemBlue
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
#endif

struct PianoAudioOutputCardView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var synth: PolyphonicPianoSynth
    @ObservedObject var midi: CoreMIDIService

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
            HStack(spacing: AppllamaTokens.Space.s8) {
                Image(systemName: iconName).foregroundStyle(AppllamaTokens.Semantic.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nguồn phát âm thanh & Thiết bị kết nối").font(.subheadline.weight(.semibold))
                    Text(routeSubtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                #if canImport(AVKit) && canImport(UIKit)
                HStack(spacing: 4) {
                    Text("Chọn loa / BT").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    SystemAudioRoutePickerButton().frame(width: 30, height: 30)
                }
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(AppllamaTokens.Semantic.surfaceSubtle)
                .clipShape(Capsule(style: .continuous))
                #endif
            }
            Picker("Nguồn âm thanh", selection: $piano.audioMode) {
                ForEach(PianoAudioOutputMode.allCases) { mode in Text(mode.shortTitle).tag(mode) }
            }
            .pickerStyle(.segmented)

            if piano.audioMode == .ipadOrBluetooth && synth.isBluetoothRoute {
                Label("Đang phát qua Bluetooth — điểm nhịp vẫn tính theo cáp USB nên không bị phạt độ trễ loa.", systemImage: "dot.radiowaves.left.and.right")
                    .font(.caption2).foregroundStyle(AppllamaTokens.Semantic.accent)
            }
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var iconName: String {
        switch piano.audioMode {
        case .hardwarePianoOnly: return "pianokeys"
        case .ipadOrBluetooth: return synth.isBluetoothRoute ? "airpodsmax" : "hifispeaker.2.fill"
        case .silentPractice: return "speaker.slash.fill"
        }
    }

    private var routeSubtitle: String {
        switch piano.audioMode {
        case .hardwarePianoOnly:
            return midi.hasHardwareDestination
                ? "Đang dùng loa đàn gốc: \(midi.connectedDestinations.joined(separator: ", ")) (iPad không phát đè tiếng)"
                : "Chế độ Loa Đàn P-45B (nhạc mẫu phát tạm loa iPad khi chưa cắm cáp USB)"
        case .ipadOrBluetooth:
            return "Đang phát đa âm 24 giọng & tăng âm trầm qua: \(synth.activeRouteName)"
        case .silentPractice:
            return "Đang tắt tiếng trên iPad — chỉ sáng phím theo đàn thật & chấm điểm"
        }
    }
}

struct FiveLineStaffCardView: View {
    @ObservedObject var piano: PianoPracticeEngine

    var body: some View {
        let steps = piano.selectedExercise.steps
        let total = max(1, steps.count)
        let curIdx = min(max(0, piano.guidedStepIndex), total - 1)
        let winStart = max(0, min(curIdx - 2, max(0, steps.count - 14)))
        let slice = Array(steps[winStart..<min(steps.count, winStart + 14)])

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Label(piano.selectedExercise.title, systemImage: "music.note.list").font(.subheadline.weight(.semibold))
                    Text("\(piano.selectedExercise.composer) • \(piano.selectedExercise.displayGuide)").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Bước \(min(curIdx + 1, total))/\(total)")
                    .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent).appllamaTabular()
            }
            Canvas { ctx, size in
                let top: CGFloat = 14; let gap: CGFloat = 10
                for line in 0..<5 {
                    let y = top + CGFloat(line) * gap
                    var p = Path(); p.move(to: CGPoint(x: 8, y: y)); p.addLine(to: CGPoint(x: size.width - 8, y: y))
                    ctx.stroke(p, with: .color(.secondary.opacity(0.32)), lineWidth: 1)
                }
                for (offset, step) in slice.enumerated() {
                    let isCurrent = (winStart + offset) == curIdx
                    let x = 28 + CGFloat(offset) * ((size.width - 48) / CGFloat(max(1, slice.count)))
                    if isCurrent {
                        ctx.fill(Path(roundedRect: CGRect(x: x - 11, y: 4, width: 22, height: size.height - 8), cornerRadius: 6),
                                 with: .color(AppllamaTokens.Primitive.goldBrand.opacity(0.22)))
                    }
                    for note in step.rightHand {
                        let y = (top + 4 * gap) - CGFloat(Int(note) - 64) * (gap * 0.30)
                        let rect = CGRect(x: x - 6, y: min(size.height - 18, max(6, y)) - 4.5, width: 12, height: 9)
                        var fill = AppllamaTokens.Semantic.accent
                        if piano.activeHeldNotes[note] != nil { fill = AppllamaTokens.Semantic.positive }
                        else if isCurrent { fill = AppllamaTokens.Primitive.goldBrand }
                        ctx.fill(Path(ellipseIn: rect), with: .color(fill))
                    }
                    for bass in step.leftHand {
                        let rect = CGRect(x: x - 5, y: size.height - 13, width: 10, height: 7)
                        ctx.fill(Path(ellipseIn: rect), with: .color(piano.activeHeldNotes[bass] != nil ? AppllamaTokens.Semantic.positive : AppllamaTokens.Primitive.navyBrand))
                    }
                }
            }
            .frame(height: 82)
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
                                offlineFallback: "Gợi ý Offline: Tập chậm lại ở 56 BPM với chế độ Tập từng bước trên đàn giả lập iPad, thả lỏng cổ tay trước khi tăng tốc.")
                        } label: { Label("Nhờ Cún nhận xét ngay", systemImage: "sparkles") }.buttonStyle(.borderedProminent)
                        ShareLink(item: report) { Label("Chia sẻ", systemImage: "square.and.arrow.up") }.buttonStyle(.bordered)
                    }
                    if !ai.latestFeedback.isEmpty { Text(ai.latestFeedback).font(.subheadline).appllamaSubPanel().textSelection(.enabled) }
                }
                .padding(AppllamaTokens.Space.s24)
            }
            .navigationTitle("Đánh giá phiên đàn")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } } }
        }
    }
}
