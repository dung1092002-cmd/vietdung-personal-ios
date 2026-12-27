import SwiftUI

/// Per-slot isolated IELTS Writing Task 1 / Task 2 draft editor column with live word counter and optional timer.
struct IOSIeltsWritingEditorPane: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @Binding var draftText: String
    let activeSlotKey: String
    let onImmediateCommit: () -> Void

    @State private var timerRunning: Bool = false
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var curDay: Int { study.progress.currentDay }

    var body: some View {
        let taskNum = studio.ieltsMode == 0 ? 1 : 2
        let minWords = taskNum == 1 ? 150 : 250
        let targetSec = taskNum == 1 ? 1200 : 2400
        let wc = IOSIeltsWritingCatalog.countWords(draftText)
        let slot = studio.writingState.slots[activeSlotKey]
        let capturedKey = activeSlotKey

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bản nháp Task \(taskNum)").font(.headline.weight(.bold))
                Spacer()
                let elapsed = slot?.elapsedSeconds ?? 0
                Text(String(format: "%02d:%02d / %02d:00", elapsed / 60, elapsed % 60, targetSec / 60))
                    .font(.caption.monospacedDigit().weight(.semibold))
                Button(timerRunning ? "Tạm dừng" : "Đếm giờ") { timerRunning.toggle() }
                    .font(.caption).buttonStyle(.bordered)
            }

            if let legacy = studio.writingState.unclassifiedLegacyDrafts[curDay], !legacy.isEmpty {
                HStack {
                    Text("Có bản nháp cũ Ngày \(curDay) chưa gắn nhãn Task.").font(.caption)
                    Spacer()
                    Button("Chèn vào Task \(taskNum)") {
                        draftText = draftText.isEmpty ? legacy : "\(draftText)\n\n\(legacy)"
                        studio.writingState.unclassifiedLegacyDrafts.removeValue(forKey: curDay)
                        onImmediateCommit()
                    }.font(.caption.weight(.semibold)).buttonStyle(.borderedProminent)
                }.appllamaSubPanel()
            }

            TextEditor(text: $draftText)
                .font(.system(size: studio.lectureFontPx - 1.5))
                .frame(minHeight: 250)
                .padding(8)
                .background(AppllamaTokens.Semantic.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onChange(of: draftText) { newValue in
                    guard !capturedKey.isEmpty, var s = studio.writingState.slots[capturedKey] else { return }
                    s.draftText = newValue
                    s.wordCount = IOSIeltsWritingCatalog.countWords(newValue)
                    s.taskNumber = taskNum
                    studio.writingState.slots[capturedKey] = s
                    studio.saveWritingState()
                }

            HStack {
                Text(wc >= minWords ? "\(wc) từ · ✓ Đã đạt mốc tối thiểu \(minWords) từ" : "\(wc) / \(minWords) từ tối thiểu")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(wc >= minWords ? AppllamaTokens.Semantic.positive : .secondary)
                Spacer()
                Text(studio.saveStatusWarning.isEmpty ? "✓ Đã lưu trên máy" : studio.saveStatusWarning)
                    .font(.caption2)
                    .foregroundStyle(studio.saveStatusWarning.isEmpty ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.danger)
            }

            HStack {
                Toggle("Đã hoàn thành Task \(taskNum)", isOn: Binding(
                    get: { studio.writingState.slots[activeSlotKey]?.isCompleted ?? false },
                    set: { val in
                        studio.writingState.slots[activeSlotKey]?.isCompleted = val
                        studio.saveWritingState()
                    }
                ))
                .font(.subheadline)
                Spacer()
                Button("Lưu nháp") {
                    onImmediateCommit()
                    study.saveEssayDraft(day: curDay, text: draftText)
                    AppllamaHaptics.success()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .appllamaCard()
        .onChange(of: activeSlotKey) { _ in timerRunning = false }
        .onReceive(clock) { _ in
            guard timerRunning, studio.ieltsMode != 1, !activeSlotKey.isEmpty else { return }
            if var s = studio.writingState.slots[activeSlotKey] {
                s.elapsedSeconds += 1
                studio.writingState.slots[activeSlotKey] = s
            }
        }
    }
}
