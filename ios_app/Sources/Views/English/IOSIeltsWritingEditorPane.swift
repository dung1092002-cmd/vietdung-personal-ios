import SwiftUI

/// Per-slot isolated IELTS Writing Task 1 / Task 2 draft editor column with live Aa scaling, word counter & preserved timer.
struct IOSIeltsWritingEditorPane: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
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
                Text("Bản nháp Task \(taskNum)")
                    .font(fontScale.font(.cardTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                Spacer()
                let elapsed = slot?.elapsedSeconds ?? 0
                Text(String(format: "%02d:%02d / %02d:00", elapsed / 60, elapsed % 60, targetSec / 60))
                    .font(fontScale.font(.meta, weight: .semibold, monospaced: true))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                Button(timerRunning ? "Tạm dừng" : "Đếm giờ") { timerRunning.toggle() }
                    .font(fontScale.font(.meta)).buttonStyle(.bordered)
            }

            if let legacy = studio.writingState.unclassifiedLegacyDrafts[curDay], !legacy.isEmpty {
                HStack {
                    Text("Có bản nháp cũ Ngày \(curDay) chưa gắn nhãn Task.")
                        .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                    Spacer()
                    Button("Chèn vào Task \(taskNum)") {
                        draftText = draftText.isEmpty ? legacy : "\(draftText)\n\n\(legacy)"
                        studio.writingState.unclassifiedLegacyDrafts.removeValue(forKey: curDay)
                        onImmediateCommit()
                    }.font(fontScale.font(.meta, weight: .semibold)).buttonStyle(.borderedProminent)
                }.appllamaSubPanel()
            }

            TextEditor(text: $draftText)
                .font(fontScale.font(.body))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 260)
                .padding(10)
                .background(EnglishStudioIosTokens.inputFieldBg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(EnglishStudioIosTokens.inputFieldBorder, lineWidth: 1))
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
                    .font(fontScale.font(.meta, weight: .semibold))
                    .foregroundStyle(wc >= minWords ? AppllamaTokens.Semantic.positive : EnglishStudioIosTokens.mutedInk)
                Spacer()
                Text(studio.saveStatusWarning.isEmpty ? "✓ Đã lưu trên máy" : studio.saveStatusWarning)
                    .font(fontScale.font(.meta))
                    .foregroundStyle(studio.saveStatusWarning.isEmpty ? AppllamaTokens.Semantic.positive : AppllamaTokens.Semantic.danger)
            }

            ViewThatFits(in: .horizontal) {
                HStack {
                    completionToggle(taskNum: taskNum)
                    Spacer()
                    saveDraftButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    completionToggle(taskNum: taskNum)
                    saveDraftButton
                }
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

    private func completionToggle(taskNum: Int) -> some View {
        Toggle("Đã hoàn thành Task \(taskNum)", isOn: Binding(
            get: { studio.writingState.slots[activeSlotKey]?.isCompleted ?? false },
            set: { val in
                studio.writingState.slots[activeSlotKey]?.isCompleted = val
                studio.saveWritingState()
            }
        ))
        .font(fontScale.font(.subbody))
        .foregroundStyle(EnglishStudioIosTokens.titleInk)
    }

    private var saveDraftButton: some View {
        Button {
            onImmediateCommit()
            study.saveEssayDraft(day: curDay, text: draftText)
            AppllamaHaptics.success()
        } label: {
            Text("Lưu nháp")
                .font(fontScale.font(.subbody, weight: .bold))
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(EnglishStudioIosTokens.goldAccent)
                .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
