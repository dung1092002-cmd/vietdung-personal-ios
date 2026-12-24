import SwiftUI
import UniformTypeIdentifiers

struct IOSCleanMusicCardView: View {
    @ObservedObject private var player = IOSCleanMusicPlayer.shared
    @ObservedObject private var bgAudio = BackgroundAudioCoordinator.shared

    @State private var showFileImporter: Bool = false
    @State private var isDraggingSlider: Bool = false
    @State private var dragPosition: Double = 0
    @State private var statusMsg: String = ""

    private static let importTypes: [UTType] = [.audiovisualContent, .audio, .mpeg4Movie, .mp3, .wav]

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Trình phát nhạc Sạch (Chống rè A/B • Chạy nền)", systemImage: "waveform.circle.fill")
                .font(.headline)

            Text(player.hasTrack
                 ? "Đang nạp: \(player.trackTitle) (\(fmtTime(player.durationSeconds)))"
                 : "Đã nhúng sẵn bài mẫu Không Đáng (0.00 dBFS) — bấm Phát nhạc hoặc mở file .mp4/.mp3/.m4a bất kỳ.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { playPauseBtn; stopBtn; sampleBtn; openBtn }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) { playPauseBtn; stopBtn }
                    HStack(spacing: 8) { sampleBtn; openBtn }
                }
            }

            if player.hasTrack {
                VStack(alignment: .leading, spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { isDraggingSlider ? dragPosition : player.positionSeconds },
                            set: { val in dragPosition = val }
                        ),
                        in: 0...max(1, player.durationSeconds),
                        onEditingChanged: { editing in
                            isDraggingSlider = editing
                            if !editing { player.seek(seconds: dragPosition) }
                        }
                    )
                    HStack {
                        Text("\(fmtTime(isDraggingSlider ? dragPosition : player.positionSeconds)) / \(fmtTime(player.durationSeconds))")
                            .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
                        Spacer()
                        Text("Đỉnh gốc: \(fmtDb(player.peakInDb)) → Ra: \(fmtDb(player.peakOutDb))")
                            .font(.caption2.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent).appllamaTabular()
                    }
                    Text("Giảm đỉnh Soft-Limiter: \(fmtDb(player.gainReductionDb)) dB • Chạy nền & Màn hình khóa đang bật.")
                        .font(.caption2).foregroundStyle(.secondary).appllamaTabular()
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { cleanAbBtn; rawAbBtn }
                VStack(alignment: .leading, spacing: 8) { cleanAbBtn; rawAbBtn }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("Pre-amp:").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach([-3.0 as Float, -4.5, -6.0], id: \.self) { db in
                        let sel = abs(player.preampDb - db) < 0.1
                        Button(sel ? "● \(String(format: "%.1f", db)) dB" : "\(String(format: "%.1f", db)) dB") {
                            player.preampDb = db; AppllamaHaptics.selection()
                        }
                        .font(.caption2.weight(.semibold)).appllamaTabular()
                        .buttonStyle(.bordered).tint(sel ? AppllamaTokens.Semantic.accent : .secondary)
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Text("Hồ sơ:").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(IOSHeadphoneEqProfile.allCases) { prof in
                        let sel = player.profile == prof
                        Button(sel ? "● \(prof.shortLabel)" : prof.shortLabel) {
                            player.profile = prof; AppllamaHaptics.selection()
                        }
                        .font(.caption2.weight(.semibold))
                        .buttonStyle(.bordered).tint(sel ? AppllamaTokens.Semantic.accent : .secondary)
                    }
                }
            }

            Toggle("Trộn âm với app khác (bật nếu muốn vừa nghe nhạc ngoài vừa gõ đàn; tắt để điều khiển Màn hình khóa)", isOn: $bgAudio.mixWithOtherApps)
                .font(.caption)

            if let err = player.lastError, !err.isEmpty {
                Text(err).font(.caption).foregroundStyle(AppllamaTokens.Semantic.danger)
            } else if !statusMsg.isEmpty {
                Text(statusMsg).font(.caption).foregroundStyle(AppllamaTokens.Semantic.positive)
            }
        }
        .appllamaCard()
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: Self.importTypes) { res in
            guard case let .success(url) = res else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let tmpCopy = FileManager.default.temporaryDirectory.appendingPathComponent("vd2_clean_\(url.lastPathComponent)")
            do {
                try? FileManager.default.removeItem(at: tmpCopy)
                try FileManager.default.copyItem(at: url, to: tmpCopy)
                let title = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
                statusMsg = "Đang giải mã \(title)…"
                Task {
                    await player.loadAndOptionallyPlay(url: tmpCopy, title: title, autoPlay: true)
                    if player.lastError == nil { statusMsg = "Đã nạp và phát nền \"\(title)\"." }
                }
            } catch {
                statusMsg = "Không mở được tệp nhạc: \(error.localizedDescription)"
            }
        }
    }

    private var playPauseBtn: some View {
        Button {
            if !player.hasTrack {
                loadSample(autoPlay: true)
            } else if player.isPlaying {
                player.pause()
            } else {
                player.play()
            }
            AppllamaHaptics.selection()
        } label: {
            Label(player.isLoading ? "Đang nạp…" : (player.isPlaying ? "Tạm dừng" : "Phát nhạc"),
                  systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                .font(.caption.weight(.bold))
        }
        .buttonStyle(.borderedProminent)
        .disabled(player.isLoading)
    }

    private var stopBtn: some View {
        Button { player.stop(); AppllamaHaptics.selection() } label: {
            Label("Dừng", systemImage: "stop.fill").font(.caption.weight(.semibold))
        }.buttonStyle(.bordered).disabled(!player.hasTrack)
    }

    private var sampleBtn: some View {
        Button { loadSample(autoPlay: false) } label: {
            Label("Bài mẫu (Không Đáng)", systemImage: "music.note").font(.caption.weight(.semibold))
        }.buttonStyle(.bordered).disabled(player.isLoading)
    }

    private var openBtn: some View {
        Button { showFileImporter = true } label: {
            Label("+ Mở file nhạc", systemImage: "folder.badge.plus").font(.caption.weight(.semibold))
        }.buttonStyle(.bordered).disabled(player.isLoading)
    }

    private var cleanAbBtn: some View {
        let on = player.antiClipEnabled
        return Button { player.antiClipEnabled = true; AppllamaHaptics.selection() } label: {
            Text(on ? "● Chống rè Sạch (Bật)" : "Chống rè Sạch (Tắt)").font(.caption.weight(.semibold))
        }.buttonStyle(.borderedProminent)
            .tint(on ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(on ? AppllamaTokens.Semantic.accentForeground : .primary)
    }

    private var rawAbBtn: some View {
        let off = !player.antiClipEnabled
        return Button { player.antiClipEnabled = false; AppllamaHaptics.selection() } label: {
            Text(off ? "● Âm gốc (Tắt lọc — so sánh)" : "Âm gốc (Tắt lọc — so sánh)").font(.caption.weight(.semibold))
        }.buttonStyle(.borderedProminent)
            .tint(off ? AppllamaTokens.Semantic.warning : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(off ? AppllamaTokens.Primitive.obsidian950 : .primary)
    }

    private func loadSample(autoPlay: Bool) {
        guard let url = player.bundledSampleUrl() else {
            statusMsg = "Chưa thấy bài mẫu khong_dang_sample.mp4 trong gói ứng dụng."
            return
        }
        statusMsg = "Đang giải mã Không Đáng (bài mẫu)…"
        Task {
            await player.loadAndOptionallyPlay(url: url, title: "Không Đáng (bài mẫu)", autoPlay: autoPlay)
            if player.lastError == nil { statusMsg = "Sẵn sàng so sánh A/B ở âm lượng cao!" }
        }
    }

    private func fmtTime(_ sec: Double) -> String {
        let s = max(0, Int(sec.isFinite ? sec : 0))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func fmtDb(_ db: Float) -> String {
        db <= -90 ? "-∞" : String(format: "%.1f dBFS", db)
    }
}
