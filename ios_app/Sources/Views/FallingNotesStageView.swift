import SwiftUI

/// 2-row Dark Studio header bar for Thác Nốt Rơi 88 Phím Pro (Portrait-safe horizontal scroll).
struct FallingNotesHeaderBar: View {
    let title: String
    let baseBpm: Double
    let totalMeasures: Int
    let currentMeasure: Int
    let isPortrait: Bool
    let isPlaying: Bool
    @Binding var muteGuideAudio: Bool
    @Binding var handFilter: FallingHandFilter
    @Binding var speedScale: Double
    @Binding var transpose: Int
    @Binding var loopA: Int?
    @Binding var loopB: Int?
    @Binding var usePedal: Bool
    @Binding var waitMode: Bool
    @Binding var showNoteLabels: Bool
    let onExit: () -> Void
    let onTogglePlay: () -> Void
    let onStepMeasure: (Int) -> Void
    let onLoopB: () -> Void
    let onMuteToggle: () -> Void

    var body: some View {
        let effBpm = Int((baseBpm * speedScale).rounded())
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: onExit) {
                    Label("Thoát", systemImage: "chevron.left").font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                }
                .background(AppllamaTokens.Primitive.studioPill).foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))

                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.caption.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                    Text(muteGuideAudio ? "Mẫu: TẮT • Chỉ tiếng đàn bạn đánh" : "\(effBpm) BPM • Ô \(currentMeasure)/\(totalMeasures)")
                        .font(.caption2).foregroundStyle(muteGuideAudio ? AppllamaTokens.Primitive.goldBrand : .white.opacity(0.68)).appllamaTabular().lineLimit(1)
                }
                Spacer(minLength: 4)

                Button { onStepMeasure(-1) } label: { Image(systemName: "backward.end.fill").font(.caption) }
                    .foregroundStyle(.white.opacity(0.85)).padding(6)
                Button(action: onTogglePlay) {
                    Label(isPlaying ? "Tạm dừng" : "Phát", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .font(.caption.weight(.bold)).padding(.horizontal, 12).padding(.vertical, 6)
                }
                .background(AppllamaTokens.Primitive.studioActive).foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
                Button { onStepMeasure(1) } label: { Image(systemName: "forward.end.fill").font(.caption) }
                    .foregroundStyle(.white.opacity(0.85)).padding(6)
            }
            .padding(.horizontal, 10).padding(.vertical, isPortrait ? 6 : 7)
            .background(AppllamaTokens.Primitive.studioRow1)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button { muteGuideAudio.toggle(); onMuteToggle() } label: {
                        Label(muteGuideAudio ? "Mẫu: TẮT (Chỉ đàn tay)" : "Mẫu: Bật",
                              systemImage: muteGuideAudio ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.caption2.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 5)
                    }
                    .background(muteGuideAudio ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Primitive.studioActive)
                    .foregroundStyle(muteGuideAudio ? AppllamaTokens.Primitive.obsidian950 : .white)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Menu { ForEach(FallingHandFilter.allCases) { f in Button(f.rawValue) { handFilter = f } } } label: {
                        pillLabel(handFilter.rawValue, icon: "hand.raised")
                    }
                    Menu {
                        ForEach([0.5, 0.75, 0.85, 1.0, 1.15, 1.3], id: \.self) { s in Button("\(Int(s * 100))% (\(Int((baseBpm * s).rounded())) BPM)") { speedScale = s } }
                    } label: { pillLabel("Tốc độ: \(Int(speedScale * 100))%", icon: "speedometer") }

                    HStack(spacing: 4) {
                        Button("−") { transpose = max(-6, transpose - 1) }.padding(.horizontal, 6)
                        Button("Tông: \(transpose > 0 ? "+" : "")\(transpose)") { transpose = 0 }.font(.caption2.weight(.semibold)).appllamaTabular()
                        Button("+") { transpose = min(6, transpose + 1) }.padding(.horizontal, 6)
                    }.foregroundStyle(.white).padding(.vertical, 4).background(AppllamaTokens.Primitive.studioPill)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Button(loopA.map { "A:\($0)" } ?? "Đoạn A") { loopA = currentMeasure; if let b = loopB, b < currentMeasure { loopB = nil } }
                        .font(.caption2.weight(.semibold)).foregroundStyle(loopA != nil ? AppllamaTokens.Primitive.goldBrand : .white.opacity(0.85))
                        .padding(.horizontal, 8).padding(.vertical, 5).background(AppllamaTokens.Primitive.studioPill).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Button(loopB.map { "B:\($0)" } ?? "Đoạn B", action: onLoopB)
                        .font(.caption2.weight(.semibold)).foregroundStyle(loopB != nil ? AppllamaTokens.Primitive.goldBrand : .white.opacity(0.85))
                        .padding(.horizontal, 8).padding(.vertical, 5).background(AppllamaTokens.Primitive.studioPill).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    if loopA != nil || loopB != nil {
                        Button("Hủy lặp") { loopA = nil; loopB = nil }.font(.caption2).foregroundStyle(.white.opacity(0.8)).padding(.horizontal, 6)
                    }
                    toggleChip("Pedal", icon: "waveform", isOn: $usePedal)
                    toggleChip("Đợi phím", icon: "clock", isOn: $waitMode)
                    toggleChip("Tên nốt", icon: "textformat", isOn: $showNoteLabels)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
            }
            .background(AppllamaTokens.Primitive.studioRow2)
            Rectangle().fill(AppllamaTokens.Primitive.studioBorder.opacity(0.6)).frame(height: 1)
        }
    }

    private func pillLabel(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon).font(.caption2.weight(.semibold)).foregroundStyle(.white)
            .padding(.horizontal, 9).padding(.vertical, 5).background(AppllamaTokens.Primitive.studioPill)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func toggleChip(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle(); AppllamaHaptics.selection() } label: {
            Label(title, systemImage: icon).font(.caption2.weight(.semibold)).padding(.horizontal, 9).padding(.vertical, 5)
        }
        .background(isOn.wrappedValue ? AppllamaTokens.Primitive.studioActive : AppllamaTokens.Primitive.studioPill)
        .foregroundStyle(isOn.wrappedValue ? AppllamaTokens.Primitive.studioIce : .white.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(isOn.wrappedValue ? AppllamaTokens.Primitive.studioAqua.opacity(0.7) : AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
    }
}
