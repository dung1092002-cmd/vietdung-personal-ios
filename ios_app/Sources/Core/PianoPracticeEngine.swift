import Foundation

@MainActor
final class PianoPracticeEngine: ObservableObject {
    let synth = PolyphonicPianoSynth()
    weak var midiOut: CoreMIDIService?

    @Published var selectedExercise: PianoExerciseSpec = PianoExerciseSpec.catalog[0] {
        didSet { stopDemo(); resetGuidedProgress() }
    }
    @Published var bpm: Int = 92
    @Published var audioMode: PianoAudioOutputMode {
        didSet {
            UserDefaults.standard.set(audioMode.rawValue, forKey: "vd2.piano.audioMode")
            if audioMode != .ipadOrBluetooth { synth.panicAllNotesOff() }
        }
    }
    @Published var armed: Bool = false
    @Published var freePlayMode: Bool = false
    @Published var loopBarsEnabled: Bool = false
    @Published var loopAttempt: Int = 1
    @Published var guidedWaitMode: Bool = true { didSet { resetGuidedProgress() } }
    @Published private(set) var guidedStepIndex: Int = 0
    @Published private(set) var isPlayingDemo: Bool = false
    @Published private(set) var activeHeldNotes: [UInt8: UInt8] = [:]
    @Published private(set) var lastPressedNote: UInt8?
    @Published private(set) var sustainPedalDown: Bool = false
    @Published private(set) var liveNotes: [UInt8] = []
    @Published private(set) var statusText: String = "Gõ phím đàn P-45B hoặc chạm đàn ảo để bắt đầu."
    @Published private(set) var history: [PianoTakeRecord] = []
    @Published var selectedTake: PianoTakeRecord?

    private var startUptimeMs: Int?
    private var recordedDown: [UInt8: (ms: Int, vel: UInt8)] = [:]
    private var captured: [RecordedNoteEvent] = []
    private var satisfiedInStep: Set<UInt8> = []
    private var demoTask: Task<Void, Never>?
    private let folder: URL

    init() {
        let savedMode = UserDefaults.standard.string(forKey: "vd2.piano.audioMode") ?? ""
        self.audioMode = PianoAudioOutputMode(rawValue: savedMode) ?? .ipadOrBluetooth
        self.bpm = PianoExerciseSpec.catalog[0].defaultBpm
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.folder = base.appendingPathComponent("VietDung2/Piano", isDirectory: true)
        loadHistory()
    }

    static func isOnBeat(bpm: Int, offsetMs: Double) -> Bool {
        guard bpm > 0 else { return false }
        return abs(offsetMs) <= min(125.0, max(45.0, 7500.0 / Double(bpm)))
    }

    var currentGuidedTargetNotes: Set<UInt8> {
        guard !selectedExercise.steps.isEmpty else { return [] }
        return Set(selectedExercise.steps[min(max(0, guidedStepIndex), selectedExercise.steps.count - 1)].allNotes)
    }

    func selectSong(_ song: PianoExerciseSpec) {
        selectedExercise = song
        bpm = song.defaultBpm
        statusText = "Đã nạp: \(song.title) (\(song.defaultBpm) BPM)."
        AppllamaHaptics.selection()
    }

    func resetGuidedProgress() { guidedStepIndex = 0; satisfiedInStep.removeAll() }

    func stopAllPlaybackAndNotes() {
        stopDemo(); activeHeldNotes.removeAll(); sustainPedalDown = false
        synth.panicAllNotesOff(); midiOut?.sendAllNotesOff()
    }

    func armRecording(freePlay: Bool) {
        stopDemo(); freePlayMode = freePlay; armed = true; startUptimeMs = nil
        recordedDown.removeAll(); captured.removeAll(); liveNotes.removeAll(); resetGuidedProgress()
        AppllamaHaptics.lightImpact()
        statusText = freePlay ? "Chờ ghi tự do — chạm nốt đầu tiên." : "Chờ ghi \(selectedExercise.title) — đánh nốt đầu tiên."
    }

    func cancelArmed() {
        armed = false; recordedDown.removeAll(); captured.removeAll()
        AppllamaHaptics.selection(); statusText = "Đã hủy chờ ghi."
    }

    func toggleSongDemo() {
        if isPlayingDemo { stopDemo(); return }
        guard !selectedExercise.steps.isEmpty else { return }
        if armed { cancelArmed() }
        isPlayingDemo = true; guidedStepIndex = 0
        let song = selectedExercise
        statusText = "Đang chạy mẫu: \(song.title)..."
        demoTask = Task { [weak self] in
            guard let self else { return }
            for (idx, step) in song.steps.enumerated() {
                if Task.isCancelled { break }
                self.guidedStepIndex = idx
                let notes = step.allNotes
                if let lead = step.rightHand.first ?? step.leftHand.first { self.lastPressedNote = lead }
                for n in notes { self.activeHeldNotes[n] = 90; self.emitSoundOn(note: n, velocity: 90, fromPhysicalMIDI: false) }
                let stepMs = max(130.0, (60_000.0 / Double(max(30, self.bpm))) * step.beats)
                try? await Task.sleep(nanoseconds: UInt64(stepMs * 0.84 * 1_000_000.0))
                for n in notes { self.activeHeldNotes.removeValue(forKey: n); self.emitSoundOff(note: n, fromPhysicalMIDI: false) }
                if Task.isCancelled { break }
                try? await Task.sleep(nanoseconds: UInt64(stepMs * 0.16 * 1_000_000.0))
            }
            if !Task.isCancelled { self.guidedStepIndex = 0; self.statusText = "Đã phát xong mẫu \(song.title). Đến lượt bạn đàn!" }
            self.isPlayingDemo = false
        }
    }

    func stopDemo() {
        guard isPlayingDemo || demoTask != nil else { return }
        demoTask?.cancel(); demoTask = nil; isPlayingDemo = false
        activeHeldNotes.removeAll(); synth.panicAllNotesOff(); midiOut?.sendAllNotesOff()
    }

    func virtualNoteDown(note: UInt8, velocity: UInt8 = 92) {
        if isPlayingDemo { stopDemo() }
        registerNoteDown(note: note, velocity: velocity, fromPhysicalMIDI: false)
    }

    func virtualNoteUp(note: UInt8) { registerNoteUp(note: note, fromPhysicalMIDI: false) }

    func handleMIDIEvent(_ event: MIDI1Event) {
        switch event.payload {
        case let .pressed(note, vel):
            if isPlayingDemo { stopDemo() }
            registerNoteDown(note: note, velocity: vel, fromPhysicalMIDI: true)
        case let .released(note, _):
            registerNoteUp(note: note, fromPhysicalMIDI: true)
        case let .sustain(val):
            sustainPedalDown = val >= 64; synth.setSustainPedal(sustainPedalDown)
        }
    }

    private func registerNoteDown(note: UInt8, velocity: UInt8, fromPhysicalMIDI: Bool) {
        activeHeldNotes[note] = velocity; lastPressedNote = note
        liveNotes = Array((liveNotes + [note]).suffix(8))
        emitSoundOn(note: note, velocity: velocity, fromPhysicalMIDI: fromPhysicalMIDI)
        advanceGuidedStepIfMatched(note: note)
        guard armed else {
            if !guidedWaitMode { statusText = "Đang nhấn \(PitchHelper.bilingual(note)) • Lực \(velocity)" }
            return
        }
        let nowMs = Int(ProcessInfo.processInfo.systemUptime * 1000)
        if startUptimeMs == nil { startUptimeMs = nowMs }
        recordedDown[note] = (max(0, nowMs - (startUptimeMs ?? nowMs)), velocity)
    }

    private func registerNoteUp(note: UInt8, fromPhysicalMIDI: Bool) {
        activeHeldNotes.removeValue(forKey: note)
        emitSoundOff(note: note, fromPhysicalMIDI: fromPhysicalMIDI)
        guard armed, let down = recordedDown.removeValue(forKey: note) else { return }
        let up = max(down.ms + 25, Int(ProcessInfo.processInfo.systemUptime * 1000) - (startUptimeMs ?? 0))
        captured.append(RecordedNoteEvent(note: note, velocity: down.vel, offsetMs: down.ms, durationMs: up - down.ms))
        statusText = "Đã thu \(captured.count) nốt."
    }

    private func advanceGuidedStepIfMatched(note: UInt8) {
        guard guidedWaitMode, !selectedExercise.steps.isEmpty, currentGuidedTargetNotes.contains(note) else { return }
        satisfiedInStep.insert(note)
        guard satisfiedInStep.isSuperset(of: currentGuidedTargetNotes) else { return }
        satisfiedInStep.removeAll()
        if guidedStepIndex + 1 < selectedExercise.steps.count {
            guidedStepIndex += 1
            let nextNames = currentGuidedTargetNotes.sorted().map(PitchHelper.bilingual).joined(separator: " + ")
            statusText = "Bước \(guidedStepIndex + 1)/\(selectedExercise.steps.count) -> Bấm: \(nextNames)"
        } else {
            guidedStepIndex = 0; AppllamaHaptics.success()
            statusText = "Tuyệt vời! Bạn đã đàn trọn bản \(selectedExercise.title)!"
        }
    }

    func emitPreviewSoundOn(note: UInt8, velocity: UInt8) { emitSoundOn(note: note, velocity: velocity, fromPhysicalMIDI: false) }
    func emitPreviewSoundOff(note: UInt8) { emitSoundOff(note: note, fromPhysicalMIDI: false) }
    func emitPreviewSustainPedal(_ down: Bool) { sustainPedalDown = down; synth.setSustainPedal(down); if audioMode == .hardwarePianoOnly { midiOut?.sendSustainPedal(down) } }
    func setPreviewVisualNote(_ note: UInt8, velocity: UInt8?) { if let v = velocity { activeHeldNotes[note] = v; lastPressedNote = note } else { activeHeldNotes.removeValue(forKey: note) } }

    private func emitSoundOn(note: UInt8, velocity: UInt8, fromPhysicalMIDI: Bool) {
        switch audioMode {
        case .silentPractice: return
        case .hardwarePianoOnly:
            if !fromPhysicalMIDI {
                if midiOut?.hasHardwareDestination == true { midiOut?.sendNoteOn(note: note, velocity: velocity) }
                else { synth.noteOn(note: note, velocity: velocity) }
            }
        case .ipadOrBluetooth: synth.noteOn(note: note, velocity: velocity)
        }
    }

    private func emitSoundOff(note: UInt8, fromPhysicalMIDI: Bool) {
        synth.noteOff(note: note)
        if audioMode == .hardwarePianoOnly && !fromPhysicalMIDI { midiOut?.sendNoteOff(note: note) }
    }

    func finishTake(interrupted: Bool = false) {
        defer { armed = false; recordedDown.removeAll() }
        for (note, down) in recordedDown {
            captured.append(RecordedNoteEvent(note: note, velocity: down.vel, offsetMs: down.ms, durationMs: 220))
        }
        guard !captured.isEmpty else { statusText = "Chưa có nốt nào được ghi."; return }
        let record = scoreAndPersist(events: captured.sorted { $0.offsetMs < $1.offsetMs }, interrupted: interrupted)
        if loopBarsEnabled { loopAttempt += 1 }
        selectedTake = record; AppllamaHaptics.success()
    }

    func deleteTake(_ take: PianoTakeRecord) {
        history.removeAll { $0.id == take.id }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("\(take.id).take.json"))
        if selectedTake?.id == take.id { selectedTake = history.first }
        AppllamaHaptics.selection()
    }

    private func scoreAndPersist(events: [RecordedNoteEvent], interrupted: Bool) -> PianoTakeRecord {
        let expectedFlat = freePlayMode ? [] : selectedExercise.expectedChords.flatMap { $0 }
        let targetSlice = Array(expectedFlat.prefix(interrupted ? min(expectedFlat.count, events.count) : expectedFlat.count))
        let al = targetSlice.isEmpty ? nil : NoteAlignment.melody(expected: targetSlice, played: events.map(\.note))
        let matched = al?.matched.count ?? 0
        let missing = (al?.missing ?? []).map { targetSlice[$0] }
        let extra = (al?.extra ?? []).map { events[$0].note }
        let beatMs = 60_000.0 / Double(max(20, bpm))
        var beatHits: Int? = nil
        if !freePlayMode, selectedExercise.scoreTiming, matched > 0, let validAl = al {
            beatHits = validAl.matched.filter { Self.isOnBeat(bpm: bpm, offsetMs: Double(events[$0.played].offsetMs) - Double($0.expected) * beatMs) }.count
        }
        let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let take = PianoTakeRecord(
            id: id, exerciseId: freePlayMode ? "FREE" : selectedExercise.id,
            title: "\(freePlayMode ? "Chơi tự do" : selectedExercise.title)\(loopBarsEnabled ? " • Lần \(loopAttempt)" : "")",
            lessonVersion: 2, bpm: bpm, recordedAtUtc: ISO8601DateFormatter().string(from: Date()),
            freePlay: freePlayMode, interrupted: interrupted, loopAttempt: loopAttempt, events: events,
            expectedChords: freePlayMode ? [] : selectedExercise.expectedChords,
            matchedCount: matched, missingNotes: missing, extraNotes: extra, onBeatCount: beatHits)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(take) { try? data.write(to: folder.appendingPathComponent("\(take.id).take.json"), options: .atomic) }
        history.insert(take, at: 0)
        statusText = freePlayMode ? "Đã lưu phiên tự do (\(events.count) nốt)." : "Khớp \(matched)/\(max(1, take.denominator)) nốt."
        return take
    }

    func loadHistory() {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        history = urls.filter { $0.pathExtension == "json" }.compactMap { try? Data(contentsOf: $0) }
            .compactMap { try? JSONDecoder().decode(PianoTakeRecord.self, from: $0) }.sorted { $0.recordedAtUtc > $1.recordedAtUtc }
        selectedTake = history.first
    }
}
