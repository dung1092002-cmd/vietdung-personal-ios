import Foundation

enum IOSEarDrillMode: String, CaseIterable, Identifiable {
    case melodyRecall = "Nghe nốt"
    case chordQuality = "Hợp âm"
    case progression = "Vòng hòa âm"
    var id: String { rawValue }
}

private struct AlfredSavedProgressPayload: Codable {
    var currentLessonId: String = ""
    var completedLessons: [String] = []
    var quizAnswers: [String: Int] = [:]
}

@MainActor
final class IOSAlfredProgressStore: ObservableObject {
    static let shared = IOSAlfredProgressStore()

    @Published var currentLessonId: String = ""
    @Published var completedLessons: Set<String> = []
    @Published var quizAnswers: [String: Int] = [:]

    private let fileUrl: URL

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("VietDung2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileUrl = dir.appendingPathComponent("alfred-progress-ios.json")
        if let data = try? Data(contentsOf: fileUrl),
           let dec = try? JSONDecoder().decode(AlfredSavedProgressPayload.self, from: data) {
            self.currentLessonId = dec.currentLessonId
            self.completedLessons = Set(dec.completedLessons)
            self.quizAnswers = dec.quizAnswers
        }
        if currentLessonId.isEmpty, let first = IOSAlfredCatalog.allLessons().first {
            currentLessonId = first.lesson.id
        }
    }

    func toggleCompleted(_ lessonId: String) {
        if completedLessons.contains(lessonId) { completedLessons.remove(lessonId) }
        else { completedLessons.insert(lessonId) }
        save()
    }

    func selectQuizAnswer(quizId: String, optionIndex: Int) {
        quizAnswers[quizId] = optionIndex
        save()
    }

    func resetQuizzes(for lesson: IOSAlfredLesson) {
        for q in (lesson.quizzes ?? []) { quizAnswers.removeValue(forKey: q.id) }
        save()
    }

    func save() {
        let payload = AlfredSavedProgressPayload(
            currentLessonId: currentLessonId,
            completedLessons: Array(completedLessons).sorted(),
            quizAnswers: quizAnswers
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: fileUrl, options: .atomic)
        }
    }
}

@MainActor
final class IOSEarTrainingStore: ObservableObject {
    static let shared = IOSEarTrainingStore()

    @Published var mode: IOSEarDrillMode = .melodyRecall { didSet { nextQuestion(playAudio: false) } }
    @Published var noteCount: Int = 3 { didSet { if mode == .melodyRecall { nextQuestion(playAudio: false) } } }
    @Published private(set) var keyName: String = "Đô trưởng"
    @Published private(set) var choices: [String] = []
    @Published private(set) var expectedChoice: String = ""
    @Published private(set) var feedback: String = "Bấm Nghe lại mẫu rồi gõ phím đàn Đô4–Đô6 tương ứng."
    @Published private(set) var lastAnswered: Bool = false
    @Published private(set) var streak: Int = 0
    @Published private(set) var bestStreak: Int = 0
    @Published private(set) var rightCount: Int = 0
    @Published private(set) var totalAsked: Int = 0

    private var targetMidis: [UInt8] = [60, 64, 67]
    private var chordSteps: [[UInt8]] = []
    private var inputCursor: Int = 0
    private var playTask: Task<Void, Never>?

    private init() { nextQuestion(playAudio: false) }

    var accuracyPercent: Int {
        totalAsked > 0 ? Int((Double(rightCount) * 100.0 / Double(totalAsked)).rounded()) : 0
    }

    func resetStats() {
        streak = 0; bestStreak = 0; rightCount = 0; totalAsked = 0
        feedback = "Đã đặt lại thống kê cảm âm."
    }

    func nextQuestion(playAudio: Bool, engine: PianoPracticeEngine? = nil) {
        lastAnswered = false; inputCursor = 0; choices = []; chordSteps = []
        let scales: [(String, [UInt8])] = [
            ("Đô trưởng", [60, 62, 64, 65, 67, 69, 71, 72]),
            ("Sol trưởng", [67, 69, 71, 72, 74, 76, 78, 79]),
            ("Fa trưởng", [65, 67, 69, 70, 72, 74, 76, 77])
        ]
        let pick = scales[Int.random(in: 0..<scales.count)]
        keyName = pick.0

        switch mode {
        case .melodyRecall:
            let cnt = min(5, max(3, noteCount))
            targetMidis = (0..<cnt).map { _ in pick.1[Int.random(in: 0..<pick.1.count)] }
            feedback = "Nghe chuỗi \(cnt) nốt rồi bấm lại đúng thứ tự trên Đàn ảo."
        case .chordQuality:
            let opts: [(String, [UInt8])] = [
                ("Trưởng (Major)", [60, 64, 67]), ("Thứ (Minor)", [60, 63, 67]),
                ("Giảm (Dim)", [60, 63, 66]), ("Tăng (Aug)", [60, 64, 68]), ("Bảy át (Dom7)", [60, 64, 67, 70])
            ]
            let c = opts[Int.random(in: 0..<opts.count)]
            expectedChoice = c.0; chordSteps = [c.1]; choices = opts.map(\.0)
            feedback = "Nghe màu sắc hợp âm rồi chọn tính chất đúng."
        case .progression:
            let progs: [(String, [[UInt8]])] = [
                ("I – IV – V – I", [[60, 64, 67], [65, 69, 72], [67, 71, 74], [60, 64, 67]]),
                ("I – V – vi – IV", [[60, 64, 67], [67, 71, 74], [69, 72, 76], [65, 69, 72]]),
                ("I – vi – IV – V", [[60, 64, 67], [69, 72, 76], [65, 69, 72], [67, 71, 74]]),
                ("ii – V – I", [[62, 65, 69], [67, 71, 74], [60, 64, 67]])
            ]
            let p = progs[Int.random(in: 0..<progs.count)]
            expectedChoice = p.0; chordSteps = p.1; choices = progs.map(\.0)
            feedback = "Nghe tiến trình hòa âm rồi chọn vòng hợp âm đúng."
        }
        if playAudio, let engine { playPrompt(engine: engine) }
    }

    func playPrompt(engine: PianoPracticeEngine) {
        playTask?.cancel()
        let seq: [[UInt8]] = mode == .melodyRecall ? targetMidis.map { [$0] } : chordSteps
        playTask = Task {
            for chord in seq {
                if Task.isCancelled { break }
                for n in chord { engine.emitPreviewSoundOn(note: n, velocity: 88) }
                try? await Task.sleep(nanoseconds: mode == .melodyRecall ? 430_000_000 : 620_000_000)
                for n in chord { engine.emitPreviewSoundOff(note: n) }
                try? await Task.sleep(nanoseconds: 110_000_000)
            }
        }
    }

    func submitNote(_ midi: UInt8) {
        guard mode == .melodyRecall, !lastAnswered, inputCursor < targetMidis.count else { return }
        if midi == targetMidis[inputCursor] {
            inputCursor += 1
            if inputCursor >= targetMidis.count {
                recordOutcome(ok: true, detail: "Chính xác! Chuỗi nốt: \(targetMidis.map(PitchHelper.solfege).joined(separator: " – ")).")
            } else {
                feedback = "Đúng nốt \(inputCursor)/\(targetMidis.count) — gõ tiếp nốt kế!"
            }
        } else {
            recordOutcome(ok: false, detail: "Chưa khớp (\(PitchHelper.solfege(midi))). Đáp án: \(targetMidis.map(PitchHelper.solfege).joined(separator: " – ")).")
        }
    }

    func submitChoice(_ pick: String) {
        guard mode != .melodyRecall, !lastAnswered else { return }
        recordOutcome(ok: pick == expectedChoice, detail: pick == expectedChoice ? "Chính xác: \(expectedChoice)!" : "Chưa đúng. Đáp án chuẩn: \(expectedChoice).")
    }

    private func recordOutcome(ok: Bool, detail: String) {
        lastAnswered = true; totalAsked += 1
        if ok { rightCount += 1; streak += 1; bestStreak = max(bestStreak, streak); AppllamaHaptics.success() }
        else { streak = 0 }
        feedback = detail
    }
}
