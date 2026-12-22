import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif

@MainActor
final class PianoPracticeEngine: ObservableObject {
    @Published var selectedExercise: PianoExerciseSpec = PianoExerciseSpec.catalog[0]
    @Published var bpm: Int = 60
    @Published var armed: Bool = false
    @Published var freePlayMode: Bool = false
    @Published var loopBarsEnabled: Bool = false
    @Published var loopAttempt: Int = 1
    @Published private(set) var liveNotes: [UInt8] = []
    @Published private(set) var statusText: String = "Sẵn sàng thử phím hoặc bật Chờ ghi."
    @Published private(set) var history: [PianoTakeRecord] = []
    @Published var selectedTake: PianoTakeRecord?

    private var startUptimeMs: Int?
    private var heldNotes: [UInt8: (ms: Int, vel: UInt8)] = [:]
    private var captured: [RecordedNoteEvent] = []
    private let folder: URL
    #if canImport(AVFoundation)
    private var activePlayer: AVAudioPlayer?
    #endif

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.folder = base.appendingPathComponent("VietDung2/Piano", isDirectory: true)
        loadHistory()
    }

    static func isOnBeat(bpm: Int, offsetMs: Double) -> Bool {
        guard bpm > 0 else { return false }
        let tolerance = min(125.0, max(45.0, 7500.0 / Double(bpm)))
        return abs(offsetMs) <= tolerance
    }

    func armRecording(freePlay: Bool) {
        freePlayMode = freePlay
        armed = true
        startUptimeMs = nil
        heldNotes.removeAll()
        captured.removeAll()
        liveNotes.removeAll()
        AppllamaHaptics.lightImpact()
        statusText = freePlay ? "Chờ ghi tự do — chạm nốt đầu tiên." : "Chờ ghi \(selectedExercise.title) — đánh nốt đầu tiên."
    }

    func cancelArmed() {
        armed = false
        heldNotes.removeAll()
        captured.removeAll()
        liveNotes.removeAll()
        AppllamaHaptics.selection()
        statusText = "Đã hủy chờ ghi."
    }

    func playExerciseDemo() {
        if let first = selectedExercise.expectedChords.compactMap(\.first).first {
            playPreviewTone(note: first)
            statusText = "Đang phát mẫu: \(selectedExercise.displayGuide)"
        }
    }

    func handleVirtualTap(note: UInt8, velocity: UInt8 = 88) {
        playPreviewTone(note: note)
        liveNotes = Array((liveNotes + [note]).suffix(8))
        guard armed else {
            statusText = "Thử phím MIDI \(note)."
            return
        }
        let nowMs = Int(ProcessInfo.processInfo.systemUptime * 1000)
        if startUptimeMs == nil { startUptimeMs = nowMs }
        let rel = max(0, nowMs - (startUptimeMs ?? nowMs))
        captured.append(RecordedNoteEvent(note: note, velocity: velocity, offsetMs: rel, durationMs: 240))
        statusText = "Đang ghi: \(captured.count) nốt."
    }

    func handleMIDIEvent(_ event: MIDI1Event) {
        let nowMs = Int(ProcessInfo.processInfo.systemUptime * 1000)
        switch event.payload {
        case let .pressed(note, vel):
            playPreviewTone(note: note)
            liveNotes = Array((liveNotes + [note]).suffix(8))
            guard armed else { return }
            if startUptimeMs == nil { startUptimeMs = nowMs }
            heldNotes[note] = (max(0, nowMs - (startUptimeMs ?? nowMs)), vel)
        case let .released(note, _):
            guard armed, let down = heldNotes.removeValue(forKey: note) else { return }
            let up = max(down.ms + 20, nowMs - (startUptimeMs ?? nowMs))
            captured.append(RecordedNoteEvent(note: note, velocity: down.vel, offsetMs: down.ms, durationMs: up - down.ms))
        case .sustain:
            break
        }
    }

    func finishTake(interrupted: Bool = false) {
        defer { armed = false; heldNotes.removeAll() }
        for (note, down) in heldNotes {
            captured.append(RecordedNoteEvent(note: note, velocity: down.vel, offsetMs: down.ms, durationMs: 200))
        }
        guard !captured.isEmpty else {
            statusText = "Chưa có nốt nào được ghi."
            return
        }
        let record = scoreAndPersist(events: captured.sorted { $0.offsetMs < $1.offsetMs }, interrupted: interrupted)
        if loopBarsEnabled { loopAttempt += 1 }
        selectedTake = record
        AppllamaHaptics.success()
    }

    func deleteTake(_ take: PianoTakeRecord) {
        history.removeAll { $0.id == take.id }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("\(take.id).take.json"))
        if selectedTake?.id == take.id { selectedTake = history.first }
        AppllamaHaptics.selection()
    }

    private func scoreAndPersist(events: [RecordedNoteEvent], interrupted: Bool) -> PianoTakeRecord {
        let expectedFlat = freePlayMode ? [] : selectedExercise.expectedChords.flatMap { $0 }
        let limit = interrupted ? min(expectedFlat.count, events.count) : expectedFlat.count
        let targetSlice = Array(expectedFlat.prefix(limit))
        let alignment = targetSlice.isEmpty ? nil : NoteAlignment.melody(expected: targetSlice, played: events.map(\.note))
        let matched = alignment?.matched.count ?? 0
        let missing = (alignment?.missing ?? []).map { targetSlice[$0] }
        let extra = (alignment?.extra ?? []).map { events[$0].note }
        var beatHits: Int? = nil
        if !freePlayMode && selectedExercise.scoreTiming && matched > 0, let al = alignment {
            let beatMs = 60_000.0 / Double(max(20, bpm))
            beatHits = al.matched.filter { pair in
                Self.isOnBeat(bpm: bpm, offsetMs: Double(events[pair.played].offsetMs) - Double(pair.expected) * beatMs)
            }.count
        }
        let id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let take = PianoTakeRecord(
            id: id, exerciseId: freePlayMode ? "FREE" : selectedExercise.id,
            title: "\(freePlayMode ? "Chơi tự do" : selectedExercise.title)\(loopBarsEnabled ? " • Lần \(loopAttempt)" : "")",
            lessonVersion: 1, bpm: bpm, recordedAtUtc: ISO8601DateFormatter().string(from: Date()),
            freePlay: freePlayMode, interrupted: interrupted, loopAttempt: loopAttempt, events: events,
            expectedChords: freePlayMode ? [] : selectedExercise.expectedChords,
            matchedCount: matched, missingNotes: missing, extraNotes: extra, onBeatCount: beatHits)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(take) {
            try? data.write(to: folder.appendingPathComponent("\(take.id).take.json"), options: .atomic)
        }
        history.insert(take, at: 0)
        statusText = freePlayMode ? "Đã lưu phiên tự do (\(events.count) nốt)." : "Khớp \(matched)/\(max(1, take.denominator)) nốt."
        return take
    }

    func loadHistory() {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        history = urls.filter { $0.pathExtension == "json" }
            .compactMap { try? Data(contentsOf: $0) }
            .compactMap { try? JSONDecoder().decode(PianoTakeRecord.self, from: $0) }
            .sorted { $0.recordedAtUtc > $1.recordedAtUtc }
        selectedTake = history.first
    }

    func playPreviewTone(note: UInt8) {
        #if canImport(AVFoundation)
        #if !os(macOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        let freq = 440.0 * pow(2.0, (Double(note) - 69.0) / 12.0)
        activePlayer = try? AVAudioPlayer(data: PianoToneSynth.buildWarmPianoWav(frequency: freq))
        activePlayer?.play()
        #endif
    }
}
