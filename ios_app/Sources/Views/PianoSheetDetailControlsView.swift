import SwiftUI

/// Compact Sheet Detail expression & practice controls row matching PC MainWindow.SheetDetail.cs:
/// Speed, Hand selection, Transpose ±6, Biểu diễn / Đều nhịp, Pedal, Metronome, and live Chord + Dynamic/Tempo readout.
struct PianoSheetDetailControlsView: View {
    let score: CompiledPianoScore
    @ObservedObject var player: ExpressiveScorePlayer
    var onToggleUrtext: (() -> Void)? = nil

    var body: some View {
        let playing = player.activeScoreId == score.id && player.isPlaying
        let expr = IOSWaterfallExpressionEvaluator.evaluate(
            score: score, playheadSec: playing ? player.playheadSec : 0,
            speedScale: player.speedScale, steadyMode: player.steadyPracticeMode
        )
        let chordHud = IOSChordHarmonyAnalyzer.hudAt(
            score: score, sec: playing ? max(0, player.playheadSec) : 0,
            transpose: player.transposeSemitones
        )

        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    Menu {
                        ForEach([0.6, 0.75, 0.85, 1.0, 1.15, 1.25], id: \.self) { s in
                            Button("Tốc độ \(Int((s * 100).rounded()))%") { player.speedScale = s }
                        }
                    } label: {
                        controlChip("Tốc độ \(Int((player.speedScale * 100).rounded()))%", icon: "speedometer", active: abs(player.speedScale - 1.0) > 0.02)
                    }

                    Menu {
                        Button("Hai tay") { player.handMode = 0 }
                        Button("Tay phải") { player.handMode = 1 }
                        Button("Tay trái") { player.handMode = 2 }
                    } label: {
                        let lbl = player.handMode == 1 ? "Tay phải" : (player.handMode == 2 ? "Tay trái" : "Hai tay")
                        controlChip(lbl, icon: "hand.raised", active: player.handMode != 0)
                    }

                    Menu {
                        ForEach(-6...6, id: \.self) { t in
                            Button(t == 0 ? "Tông gốc (0)" : "Tông \(t > 0 ? "+" : "")\(t)") { player.transposeSemitones = t }
                        }
                    } label: {
                        let t = player.transposeSemitones
                        controlChip(t == 0 ? "Tông gốc (0)" : "Tông \(t > 0 ? "+" : "")\(t)", icon: "tuningfork", active: t != 0)
                    }

                    Button {
                        if let onToggleUrtext { onToggleUrtext() } else { player.urtextMode.toggle() }
                        AppllamaHaptics.selection()
                    } label: {
                        controlChip(player.urtextMode ? "Chế độ: Nguyên phổ" : "Chế độ: Biểu cảm", icon: "book.pages", active: player.urtextMode)
                    }.buttonStyle(.plain)

                    Button {
                        player.steadyPracticeMode.toggle()
                        AppllamaHaptics.selection()
                    } label: {
                        controlChip(player.steadyPracticeMode ? "Đều nhịp tập" : "Biểu diễn", icon: "music.note", active: !player.steadyPracticeMode)
                    }.buttonStyle(.plain)

                    Button {
                        player.usePedal.toggle()
                        AppllamaHaptics.selection()
                    } label: {
                        controlChip(player.usePedal ? "Pedal: Bật" : "Pedal: Tắt", icon: "waveform", active: player.usePedal)
                    }.buttonStyle(.plain)

                    Button {
                        player.metronomeEnabled.toggle()
                        AppllamaHaptics.selection()
                    } label: {
                        controlChip(player.metronomeEnabled ? "Đếm nhịp: Bật" : "Đếm nhịp: Tắt", icon: "metronome", active: player.metronomeEnabled)
                    }.buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                if let ch = chordHud {
                    Text("Hợp âm: \(ch.chordSymbol) (\(ch.roman)) • Giọng: \(ch.keyLabel)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppllamaTokens.Semantic.accent)
                }
                Spacer(minLength: 4)
                Text("Sắc thái: \(expr.dynSymbol) (\(expr.dynLabelVi)) • \(expr.tempoLabelVi) • \(Int(expr.liveBpm.rounded())) BPM")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .appllamaTabular()
            }

            Text(playing
                 ? "Đang phát (\(player.urtextMode ? "Nguyên phổ" : "Biểu cảm")) • Ô \(player.currentMeasure)/\(score.totalMeasures) • \(Int((player.speedScale * 100).rounded()))% • Tông \(player.transposeSemitones >= 0 ? "+" : "")\(player.transposeSemitones)"
                 : "Bấm Nghe bản nhạc hoặc chạm trực tiếp lên bất kỳ ô nhịp nào trên bản nhạc.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .appllamaTabular()
        }
    }

    private func controlChip(_ label: String, icon: String, active: Bool) -> some View {
        Label(label, systemImage: icon)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(active ? AppllamaTokens.Primitive.goldBrand.opacity(0.24) : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(.primary)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppllamaTokens.Semantic.hairline, lineWidth: 1))
    }
}
