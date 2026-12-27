import SwiftUI

/// Permanent 3-way IELTS workspace: Reading | Writing Task 1 (offline 7-type visual beside editor) | Writing Task 2.
struct IOSIeltsWritingWorkspaceView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var ai: IndependentAiClient
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @State private var inlineZoom: CGFloat = 1.0
    @State private var showFullscreenVisual: Bool = false
    @State private var draftText: String = ""
    @State private var activeSlotKey: String = ""

    private var curDay: Int { study.progress.currentDay }
    private var bundle: IOSIeltsDayWritingBundle? { IOSIeltsWritingCatalog.shared.bundle(forDay: curDay) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            topModeAndDayBar

            if studio.ieltsMode == 1 {
                IOSIeltsReadingWorkspaceView(studio: studio, isRegular: isRegular)
            } else {
                writingSplitOrStack
            }
        }
        .onAppear { loadActiveSlotIntoEditor() }
        .onChange(of: study.progress.currentDay) { _ in loadActiveSlotIntoEditor() }
        .onChange(of: studio.ieltsMode) { _ in loadActiveSlotIntoEditor() }
        .fullScreenCover(isPresented: $showFullscreenVisual) {
            if let t1 = bundle?.Task1 {
                IOSIeltsTask1FullscreenSheet(item: t1)
                    .preferredColorScheme(themeMode == "light" ? .light : (themeMode == "dark" ? .dark : nil))
            }
        }
    }

    private var topModeAndDayBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    threeModeButtons
                    Spacer(minLength: 8)
                    daySelectorMenu
                }
                VStack(alignment: .leading, spacing: 8) {
                    threeModeButtons
                    daySelectorMenu
                }
            }
        }
        .appllamaCard(padding: 12)
    }

    private var threeModeButtons: some View {
        HStack(spacing: 6) {
            modePill("Reading", mode: 1)
            modePill("Writing Task 1", mode: 0)
            modePill("Writing Task 2", mode: 2)
        }
    }

    private func modePill(_ title: String, mode: Int) -> some View {
        let active = studio.ieltsMode == mode
        return Button {
            commitCurrentDraftImmediate()
            AppllamaHaptics.selection()
            studio.selectIeltsMode(mode)
        } label: {
            Text(title)
                .font(fontScale.font(.subbody, weight: active ? .bold : .medium))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(active ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
                .foregroundStyle(active ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var daySelectorMenu: some View {
        HStack(spacing: 6) {
            Button { commitCurrentDraftImmediate(); study.selectDay(curDay - 1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(.bordered).disabled(curDay <= 1)
            Menu {
                ForEach([1, 2, 3, 4, 5, 6, 7, 15, 30, 60, 90, 120, 180, 240, 300, 360], id: \.self) { d in
                    Button("Ngày \(d) / 360") { commitCurrentDraftImmediate(); study.selectDay(d) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Ngày \(curDay)")
                        .font(fontScale.font(.subbody, weight: .semibold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                        .appllamaTabular()
                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(AppllamaTokens.Semantic.surfaceSubtle)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            Button { commitCurrentDraftImmediate(); study.selectDay(curDay + 1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(.bordered).disabled(curDay >= 360)
        }
    }

    @ViewBuilder
    private var writingSplitOrStack: some View {
        let editorPane = IOSIeltsWritingEditorPane(
            studio: studio, study: study, draftText: $draftText,
            activeSlotKey: activeSlotKey, onImmediateCommit: commitCurrentDraftImmediate
        )
        if isRegular && fontScale.basePx <= 20 {
            HStack(alignment: .top, spacing: 16) {
                leftPromptAndVisualColumn.frame(maxWidth: .infinity)
                editorPane.frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                if studio.ieltsMode == 0, bundle?.Task1.Visual != nil {
                    Button { showFullscreenVisual = true } label: {
                        Label("Xem hình đề bài (Mở lớn)", systemImage: "chart.bar.xaxis")
                            .font(fontScale.font(.subbody, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(EnglishStudioIosTokens.goldAccent)
                            .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                leftPromptAndVisualColumn
                editorPane
            }
        }
    }

    @ViewBuilder
    private var leftPromptAndVisualColumn: some View {
        if studio.ieltsMode == 0 {
            let t1 = bundle?.Task1
            let check = IOSIeltsWritingCatalog.validateVisual(t1)
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Academic Writing Task 1 · Tối thiểu 150 từ · Gợi ý 20 phút")
                        .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if let t1 {
                        Text("Mã đề: \(t1.PromptId)  ·  \(t1.VisualTypeLabelVi)  ·  \(t1.SourceBadgeVi)")
                            .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        Text(t1.PromptEn).font(fontScale.font(.body)).foregroundStyle(EnglishStudioIosTokens.bodyInk).lineSpacing(3).textSelection(.enabled)
                    }
                }
                .appllamaCard()

                if check.ok, let t1, let vis = t1.Visual {
                    HStack(spacing: 8) {
                        Button("− Thu nhỏ") { inlineZoom = max(0.75, inlineZoom - 0.2) }.buttonStyle(.bordered).font(fontScale.font(.meta))
                        Button("Vừa khung (\(Int((inlineZoom * 100).rounded()))%)") { inlineZoom = 1.0 }.buttonStyle(.bordered).font(fontScale.font(.meta))
                        Button("+ Phóng to") { inlineZoom = min(1.8, inlineZoom + 0.2) }.buttonStyle(.bordered).font(fontScale.font(.meta))
                        Spacer(minLength: 4)
                        Button("Toàn màn hình") { showFullscreenVisual = true }
                            .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                    }
                    IOSIeltsTask1VisualCanvasView(spec: vis, zoomScale: inlineZoom)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Đề chưa đủ điều kiện hiển thị hình", systemImage: "exclamationmark.triangle.fill")
                            .font(fontScale.font(.subbody, weight: .bold)).foregroundStyle(AppllamaTokens.Semantic.danger)
                        Text(check.errorVi).font(fontScale.font(.meta))
                        HStack {
                            Button("Tải lại dữ liệu hình") { IOSIeltsWritingCatalog.shared.ensureLoaded(); loadActiveSlotIntoEditor() }.buttonStyle(.bordered)
                            Button("Chuyển đề kế tiếp") { commitCurrentDraftImmediate(); study.selectDay(min(360, curDay + 1)) }.buttonStyle(.borderedProminent)
                        }
                    }
                    .appllamaCard()
                }

                if let t1 {
                    DisclosureGroup("Hướng dẫn triển khai & chọn ý") { Text(t1.StrategyGuideVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.bodyInk).padding(.top, 6) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                    DisclosureGroup("Tiêu chí chấm Task 1 (Task Achievement & 3 tiêu chí)") { Text(t1.RubricVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.bodyInk).padding(.top, 6) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                    DisclosureGroup("Bài mẫu tham khảo tự biên soạn (Offline)") { Text(t1.ModelAnswerEn).font(fontScale.font(.body)).foregroundStyle(EnglishStudioIosTokens.bodyInk).lineSpacing(3).padding(.top, 6).textSelection(.enabled) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                }
            }
        } else {
            let t2 = bundle?.Task2
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Academic Writing Task 2 · Tối thiểu 250 từ · Gợi ý 40 phút")
                        .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if let t2 {
                        Text("Mã đề: \(t2.PromptId)  ·  \(t2.EssayTypeLabelVi)  ·  \(t2.SourceBadgeVi)")
                            .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        Text(t2.PromptEn).font(fontScale.font(.body, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.titleInk).lineSpacing(3).textSelection(.enabled).appllamaSubPanel()
                    }
                    Text("Lưu ý: Gợi ý 4 đoạn hoặc khoảng 250–290 từ chỉ là định hướng luyện tập; bài viết trên 290 từ hoàn toàn hợp lệ, không có giới hạn từ tối đa.")
                        .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                }
                .appllamaCard()

                if let t2 {
                    DisclosureGroup("Hướng dẫn lập dàn ý Task 2") { Text(t2.PlanningGuideVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.bodyInk).padding(.top, 6) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                    DisclosureGroup("Tiêu chí chấm Task 2 (Task Response & 3 tiêu chí)") { Text(t2.RubricVi).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.bodyInk).padding(.top, 6) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                    DisclosureGroup("Bài luận mẫu tham khảo tự biên soạn (Offline)") { Text(t2.ModelAnswerEn).font(fontScale.font(.body)).foregroundStyle(EnglishStudioIosTokens.bodyInk).lineSpacing(3).padding(.top, 6).textSelection(.enabled) }.font(fontScale.font(.subbody, weight: .semibold)).appllamaCard()
                }
            }
        }
    }

    private func loadActiveSlotIntoEditor() {
        let taskNum = studio.ieltsMode == 0 ? 1 : 2
        let lid = bundle?.LessonId ?? String(format: "IELTS_D%03d", curDay)
        let pid = taskNum == 1 ? (bundle?.Task1.PromptId ?? String(format: "WT1_D%03d", curDay)) : (bundle?.Task2.PromptId ?? String(format: "WT2_D%03d", curDay))
        let key = IOSIeltsWritingCatalog.makeSlotKey(lessonId: lid, taskNumber: taskNum, promptId: pid)
        activeSlotKey = key
        if let existing = studio.writingState.slots[key] {
            draftText = existing.draftText
        } else {
            let rec = IOSIeltsWritingSlotRecord(slotKey: key, lessonId: lid, dayNumber: curDay, taskNumber: taskNum, promptId: pid)
            studio.writingState.slots[key] = rec
            draftText = ""
        }
    }

    private func commitCurrentDraftImmediate() {
        guard studio.ieltsMode != 1, !activeSlotKey.isEmpty, var slot = studio.writingState.slots[activeSlotKey] else { return }
        slot.draftText = draftText
        slot.wordCount = IOSIeltsWritingCatalog.countWords(draftText)
        slot.taskNumber = studio.ieltsMode == 0 ? 1 : 2
        studio.writingState.slots[activeSlotKey] = slot
        studio.saveWritingState()
    }
}
