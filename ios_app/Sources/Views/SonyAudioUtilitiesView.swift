import SwiftUI

struct SonyAudioUtilitiesView: View {
    @ObservedObject var synth: PolyphonicPianoSynth
    @ObservedObject var piano: PianoPracticeEngine

    @AppStorage("vd2.util.iosAdaptOff") private var iosAdaptOff: Bool = true
    @AppStorage("vd2.util.iosEqOff") private var iosEqOff: Bool = true
    @AppStorage("vd2.util.iosSoundCheckOn") private var iosSoundCheckOn: Bool = true

    @State private var activeNotes: [UInt8] = []
    @State private var playbackTask: Task<Void, Never>?
    @State private var isSweeping: Bool = false
    @State private var isAncRunning: Bool = false
    @State private var ancSecondsLeft: Int = 0

    private static let highKeys: [(label: String, midi: UInt8)] = [
        ("C6", 84), ("E6", 88), ("G6", 91), ("C7", 96), ("E7", 100), ("G7", 103), ("C8", 108)
    ]

    var body: some View {
        GeometryReader { geo in
            let useTwoCols = geo.size.width >= 720 && geo.size.width >= geo.size.height
            ScrollView {
                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                    routeBannerCard
                    IOSCleanMusicCardView()
                    SonyTouchLockCardView()
                    pianoHighKeyAbCard
                    sonyNvramGrid(useTwoCols: useTwoCols)
                    iosChecklistAndAncCard
                }
                .appllamaReadableColumn(isRegular: useTwoCols, maxWidth: 920)
            }
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Tiện ích")
        .navigationBarTitleDisplayMode(.large)
        .onDisappear { stopUtilityPlayback() }
    }

    private var routeBannerCard: some View {
        HStack(spacing: AppllamaTokens.Space.s12) {
            Image(systemName: synth.isBluetoothRoute ? "airpodsmax" : "hifispeaker.2.fill")
                .font(.title3).foregroundStyle(AppllamaTokens.Semantic.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Đường ra âm thanh: \(synth.activeRouteName)").font(.subheadline.weight(.semibold))
                Text(synth.isBluetoothRoute
                     ? "Đang phát qua Bluetooth — khuyến nghị giữ Trần Sạch (-2.5 dBFS) chống vỡ đỉnh AAC."
                     : "Khử rè quãng cao Piano C6–C8 (khóa bồi âm < 19.500 Hz) & Chuẩn hóa Sony.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { synth.refreshRouteInfo(); AppllamaHaptics.selection() } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.bordered).accessibilityLabel("Làm mới đường ra âm thanh")
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
    }

    private var pianoHighKeyAbCard: some View {
        let clean = synth.bluetoothCleanHeadroom
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Bàn Test Nốt Cao Piano A/B (C6–C8)", systemImage: "waveform.path.ecg").font(.headline)
            Text("Đang dùng: \(clean ? "Trần Sạch (-2.5 dBFS, giới hạn tuyến tính 20Hz–20kHz)" : "Đỉnh Gốc (0.0 dBFS)"). Toàn bộ bồi âm W3–W8 và xung búa H4/H7 được khóa dưới 19.500 Hz.")
                .font(.caption).foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.highKeys, id: \.midi) { item in
                        Button { playSingleHighKey(item.midi) } label: {
                            Text(item.label).font(.subheadline.weight(.semibold)).appllamaTabular()
                                .frame(minWidth: 54, minHeight: 42)
                        }.buttonStyle(.bordered)
                    }
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { cleanHeadroomBtn(clean); rawPeakBtn(clean) }
                VStack(alignment: .leading, spacing: 8) { cleanHeadroomBtn(clean); rawPeakBtn(clean) }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { sweepBtn; stopBtn }
                VStack(alignment: .leading, spacing: 8) { sweepBtn; stopBtn }
            }
        }
        .appllamaCard()
    }

    private func cleanHeadroomBtn(_ clean: Bool) -> some View {
        Button { synth.bluetoothCleanHeadroom = true; AppllamaHaptics.selection() } label: {
            Text(clean ? "● Đang bật: Trần Sạch (-2.5 dBFS)" : "Chuyển sang: Trần Sạch (-2.5 dBFS)").font(.caption.weight(.semibold))
        }.buttonStyle(.borderedProminent).tint(clean ? AppllamaTokens.Semantic.accent : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(clean ? AppllamaTokens.Semantic.accentForeground : .primary)
    }

    private func rawPeakBtn(_ clean: Bool) -> some View {
        Button { synth.bluetoothCleanHeadroom = false; AppllamaHaptics.selection() } label: {
            Text(!clean ? "● Đang bật: Đỉnh Gốc (0.0 dBFS)" : "Chuyển sang: Đỉnh Gốc (0.0 dBFS)").font(.caption.weight(.semibold))
        }.buttonStyle(.borderedProminent).tint(!clean ? AppllamaTokens.Semantic.warning : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(!clean ? AppllamaTokens.Primitive.obsidian950 : .primary)
    }

    private var sweepBtn: some View {
        Button { startHighChordSweep() } label: { Label(isSweeping ? "Đang quét C6–C8…" : "Quét hợp âm C6–C8", systemImage: "music.quarternote.3").font(.caption.weight(.bold)) }
            .buttonStyle(.borderedProminent).disabled(isSweeping)
    }

    private var stopBtn: some View {
        Button { stopUtilityPlayback(); synth.panicAllNotesOff() } label: { Label("Dừng tiếng đàn", systemImage: "stop.fill").font(.caption.weight(.semibold)) }
            .buttonStyle(.bordered).disabled(!isSweeping && !isAncRunning && activeNotes.isEmpty)
    }

    private func sonyNvramGrid(useTwoCols: Bool) -> some View {
        let cols = useTwoCols ? [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)] : [GridItem(.flexible())]
        return LazyVGrid(columns: cols, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label("Sony WF-1000XM5 (lưu NVRAM)", systemImage: "earbuds").font(.headline)
                Text("• DSEE Extreme: TẮT (không nội suy hài giả).").font(.caption)
                Text("• EQ: Off (hoặc phẳng -2 dB cả 5 cột + Clear Bass: 0).").font(.caption)
                Text("• Giữ kết nối Stereo AAC sạch khi luyện đàn trên iPhone/iPad.").font(.caption).foregroundStyle(.secondary)
            }.appllamaCard(padding: AppllamaTokens.Space.s12)

            VStack(alignment: .leading, spacing: 6) {
                Label("Sony WH-XB910N (lưu NVRAM)", systemImage: "headphones").font(.headline)
                Text("• DSEE Extreme: TẮT (giữ nguyên âm gốc của đàn).").font(.caption)
                Text("• EQ phẳng -2 dB cả 5 cột + Clear Bass: -1 (khử méo xuyên điều chế màng 40mm).").font(.caption)
                Text("• Tránh kênh Hands-Free AG 16 kHz khi nghe nhạc/tập đàn.").font(.caption).foregroundStyle(.secondary)
            }.appllamaCard(padding: AppllamaTokens.Space.s12)
        }
    }

    private var iosChecklistAndAncCard: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label("Checklist iOS/iPadOS & Bài test 5 giây ANC", systemImage: "checklist").font(.headline)
            Toggle("Thích nghi tai nghe: TẮT", isOn: $iosAdaptOff).font(.subheadline)
            Toggle("Nhạc -> EQ: Tắt", isOn: $iosEqOff).font(.subheadline)
            Toggle("Sound Check: Bật", isOn: $iosSoundCheckOn).font(.subheadline)
            Divider()
            Text("Đeo tai nghe, bấm test 5 giây (ngân C6–G6–C7) rồi gạt ANC Bật vs Tắt ở nửa sau để so sánh độ tĩnh nền và quãng cao.")
                .font(.caption).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ancStartBtn; ancStopBtn }
                VStack(alignment: .leading, spacing: 8) { ancStartBtn; ancStopBtn }
            }
        }
        .appllamaCard()
    }

    private var ancStartBtn: some View {
        Button { startAncFiveSecondTest() } label: {
            Label(isAncRunning ? "Đang test ANC (\(ancSecondsLeft)s)…" : "Test 5 giây ANC Bật vs Tắt", systemImage: "ear.and.waveform")
                .font(.caption.weight(.bold)).appllamaTabular()
        }
        .buttonStyle(.borderedProminent).disabled(isAncRunning)
    }

    private var ancStopBtn: some View {
        Button("Dừng test ANC") { stopUtilityPlayback() }.font(.caption.weight(.semibold))
            .buttonStyle(.bordered).disabled(!isAncRunning)
    }

    private func playSingleHighKey(_ midi: UInt8) {
        stopUtilityPlayback()
        piano.stopDemo()
        activeNotes = [midi]
        synth.noteOn(note: midi, velocity: 94)
        playbackTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 850_000_000)
            guard !Task.isCancelled else { return }
            stopUtilityPlayback()
        }
    }

    private func startHighChordSweep() {
        guard !isSweeping else { return }
        stopUtilityPlayback()
        piano.stopDemo()
        isSweeping = true
        synth.setSustainPedal(true)
        playbackTask = Task { @MainActor in
            for item in Self.highKeys {
                guard !Task.isCancelled else { return }
                activeNotes.append(item.midi)
                synth.noteOn(note: item.midi, velocity: 96)
                try? await Task.sleep(nanoseconds: 220_000_000)
            }
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard !Task.isCancelled else { return }
            stopUtilityPlayback()
        }
    }

    private func startAncFiveSecondTest() {
        guard !isAncRunning else { return }
        stopUtilityPlayback()
        piano.stopDemo()
        isAncRunning = true; ancSecondsLeft = 5
        synth.setSustainPedal(true)
        for n: UInt8 in [84, 91, 96] { activeNotes.append(n); synth.noteOn(note: n, velocity: 88) }
        playbackTask = Task { @MainActor in
            for remaining in stride(from: 4, through: 0, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                ancSecondsLeft = remaining
            }
            stopUtilityPlayback()
        }
    }

    private func stopUtilityPlayback() {
        playbackTask?.cancel(); playbackTask = nil
        isSweeping = false; isAncRunning = false; ancSecondsLeft = 0
        for n in activeNotes { synth.noteOff(note: n) }
        activeNotes.removeAll()
        synth.setSustainPedal(false)
    }
}
