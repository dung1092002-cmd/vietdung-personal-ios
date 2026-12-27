import SwiftUI

/// Daily Scheduled Oxford 30/40 New Words Workspace (delegating unactivated Plan Picker & Due SRS Queue).
struct IOSOxfordDailySessionView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    @State private var hideMeanings: Bool = false
    @State private var showExampleVi: Bool = true
    @State private var revealedWordIds: Set<String> = []

    var body: some View {
        let ox = IOSOxfordCatalog.shared
        let _ = ox.ensureLoaded()
        let today = studio.todayVnKey
        let dueCards = IOSOxfordSrsEngine.dueQueue(studio.oxfordCourse, todayVn: today)

        if studio.vocabSubMode == 2 {
            IOSOxfordDueSrsPanelView(studio: studio, dueCards: dueCards, revealedWordIds: $revealedWordIds)
        } else if !studio.oxfordCourse.isActivated {
            IOSOxfordPlanPickerPanelView(studio: studio, study: study)
        } else {
            dailyScheduledWorkspace(ox: ox, dueCards: dueCards, today: today)
        }
    }

    private func dailyScheduledWorkspace(ox: IOSOxfordCatalog, dueCards: [IOSOxfordCardSrsState], today: String) -> some View {
        let totalSess = max(1, studio.oxfordSchedule.count)
        let slot = studio.viewingSessionSlot ?? IOSOxfordSessionSlot(
            sessionNumber: 1, mappedLessonDay: 1, mappedLessonId: "IELTS_D001", topicVi: "",
            isReviewOnly: false, isFinalSummary: false, newWordIds: [], partSlices: [], cumulativeIntroduced: 0
        )
        let doneInSlot = slot.newWordIds.filter { studio.oxfordCourse.cards[$0] != nil }.count
        let summary = IOSOxfordSrsEngine.summarize(studio.oxfordCourse, todayVn: today)
        let curChoice = studio.oxfordCourse.sessionLoadChoices[slot.sessionNumber] ?? .keepPlan
        let isNaturalReview = (slot.sessionNumber % studio.oxfordCourse.plan.cycleLength) == 0 || slot.isFinalSummary

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        sessionNavControls(slot: slot, totalSess: totalSess)
                        Spacer()
                        paceAndContinueBar(slot: slot, doneInSlot: doneInSlot)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        sessionNavControls(slot: slot, totalSess: totalSess)
                        paceAndContinueBar(slot: slot, doneInSlot: doneInSlot)
                    }
                }

                Text("Ngày thực tế (VN): \(today)  ·  Buổi Oxford \(slot.sessionNumber)/\(totalSess) (ghép giáo trình Ngày \(slot.mappedLessonDay)/360)  ·  Từ mới: \(doneInSlot)/\(slot.newWordIds.count)  ·  Cần ôn: \(summary.totalDueCount) thẻ  ·  Đã gặp: \(summary.encounteredCount)/2.991")
                    .font(fontScale.font(.meta, weight: .medium))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)

                if !isNaturalReview {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            loadChoiceBtn("Đủ chỉ tiêu (\(studio.oxfordCourse.plan.baseQuota) từ)", choice: .keepPlan, current: curChoice)
                            loadChoiceBtn("Học một nửa (\(studio.oxfordCourse.plan.baseQuota / 2) ID)", choice: .halfNewToday, current: curChoice)
                            loadChoiceBtn("Ôn trước (0 từ mới)", choice: .reviewFirstPauseNew, current: curChoice)
                        }
                    }
                }
            }
            .appllamaCard(padding: 12)

            if slot.isReviewOnly || slot.newWordIds.isEmpty {
                reviewOnlyBanner(slot: slot, isNaturalReview: isNaturalReview, dueCount: dueCards.count)
            } else if isRegular && fontScale.basePx <= 20 {
                HStack(alignment: .top, spacing: 16) {
                    scheduledSlicesList(slot: slot).frame(width: 290)
                    scheduledSliceWordsDetail(ox: ox, slot: slot).frame(maxWidth: .infinity)
                }
            } else {
                scheduledSlicesList(slot: slot)
                scheduledSliceWordsDetail(ox: ox, slot: slot)
            }
        }
    }

    private func reviewOnlyBanner(slot: IOSOxfordSessionSlot, isNaturalReview: Bool, dueCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isNaturalReview
                 ? "Buổi \(slot.sessionNumber) là Ngày chuyên ôn tập theo chu kỳ (0 từ mới hôm nay)."
                 : "Buổi \(slot.sessionNumber) đang đặt ở chế độ Ôn trước (0 từ mới — các từ chưa học đã dời an toàn sang buổi kế).")
                .font(fontScale.font(.cardTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
            Text("Hiện có \(dueCount) thẻ đến hạn/quá hạn cần ôn tập trên toàn kho.")
                .font(fontScale.font(.subbody))
                .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
            Button("Vào ôn \(dueCount) thẻ đến hạn →") { studio.vocabSubMode = 2 }
                .font(fontScale.font(.meta, weight: .bold))
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(EnglishStudioIosTokens.goldAccent)
                .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EnglishStudioIosTokens.warmBannerBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(EnglishStudioIosTokens.warmBannerBorder, lineWidth: 1))
    }

    private func sessionNavControls(slot: IOSOxfordSessionSlot, totalSess: Int) -> some View {
        HStack(spacing: 6) {
            if studio.viewingSessionNumber != studio.oxfordCourse.activeSessionNumber {
                Button("Hôm nay (Buổi \(studio.oxfordCourse.activeSessionNumber))") { studio.jumpToActiveOxfordSession() }
                    .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
            }
            Button { studio.inspectOxfordSession(slot.sessionNumber - 1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(.bordered).disabled(slot.sessionNumber <= 1)
            Menu {
                ForEach([1, 2, 6, 7, 8, 14, 15, 30, 60, 90, totalSess].filter { $0 <= totalSess }, id: \.self) { s in
                    Button("Xem Buổi \(s)/\(totalSess)") { studio.inspectOxfordSession(s) }
                }
            } label: {
                Text("Buổi \(slot.sessionNumber)/\(totalSess) ▾")
                    .font(fontScale.font(.subbody, weight: .bold)).appllamaTabular()
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(EnglishStudioIosTokens.selectedRowBg)
                    .foregroundStyle(EnglishStudioIosTokens.selectedRowInk)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(EnglishStudioIosTokens.selectedRowBorder, lineWidth: 1))
            }
            Button { studio.inspectOxfordSession(slot.sessionNumber + 1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(.bordered).disabled(slot.sessionNumber >= totalSess)
        }
    }

    private func paceAndContinueBar(slot: IOSOxfordSessionSlot, doneInSlot: Int) -> some View {
        HStack(spacing: 6) {
            Menu(studio.oxfordCourse.plan.shortLabelVi + " ▾") {
                Button("Nhịp A · 30 từ/buổi (6 học + 1 ôn)") { studio.switchOxfordPace(.steady30) }
                Button("Nhịp B · 40 từ/buổi (5 học + 1 ôn · 90 buổi)") { studio.switchOxfordPace(.sprint90) }
            }
            .font(fontScale.font(.meta, weight: .semibold))

            if !slot.partSlices.isEmpty {
                Button(doneInSlot >= slot.newWordIds.count ? "Xem lại" : "Tiếp tục →") {
                    studio.syncSelectedSliceForViewingSession()
                }
                .font(fontScale.font(.meta, weight: .bold))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(EnglishStudioIosTokens.goldAccent)
                .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
                .clipShape(Capsule()).buttonStyle(.plain)
            }
        }
    }

    private func loadChoiceBtn(_ label: String, choice: IOSOxfordLoadChoice, current: IOSOxfordLoadChoice) -> some View {
        let active = current == choice
        return Button(label) { studio.setViewingSessionLoadChoice(choice) }
            .font(fontScale.font(.meta, weight: active ? .bold : .medium))
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(active ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
            .foregroundStyle(active ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
            .clipShape(Capsule()).buttonStyle(.plain)
    }

    private func scheduledSlicesList(slot: IOSOxfordSessionSlot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Phần xếp cho Buổi \(slot.sessionNumber) (\(slot.newWordIds.count) từ)")
                .font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            ForEach(Array(slot.partSlices.enumerated()), id: \.element.id) { idx, sl in
                let sel = idx == min(max(0, studio.selectedTodaySliceIdx), max(0, slot.partSlices.count - 1))
                let done = sl.sliceWordIds.filter { studio.oxfordCourse.cards[$0] != nil }.count
                Button { studio.selectedTodaySliceIdx = idx } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(sl.displayTitle).font(fontScale.font(.subbody, weight: sel ? .bold : .semibold))
                                .foregroundStyle(sel ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.titleInk)
                            Spacer()
                            Text("\(done)/\(sl.sliceWordIds.count) từ").font(fontScale.font(.meta, weight: .semibold)).appllamaTabular()
                                .foregroundStyle(done >= sl.sliceWordIds.count ? AppllamaTokens.Semantic.positive : EnglishStudioIosTokens.cefrBadgeInk)
                        }
                        Text(sl.isContinuation ? "Tiếp tục phần dở · \(sl.situationVi)" : (sl.isPartialOfFullPart ? "Học \(sl.sliceWordIds.count)/\(sl.fullPartWordCount) từ · \(sl.situationVi)" : sl.situationVi))
                            .font(fontScale.font(.meta))
                            .foregroundStyle(sel ? EnglishStudioIosTokens.selectedRowInk : EnglishStudioIosTokens.mutedInk)
                    }
                    .padding(10)
                    .background(sel ? EnglishStudioIosTokens.selectedRowBg : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(sel ? EnglishStudioIosTokens.selectedRowBorder : AppllamaTokens.Semantic.hairline, lineWidth: sel ? 1.5 : 1))
                }
                .buttonStyle(.plain)
            }
        }
        .appllamaCard()
    }

    private func scheduledSliceWordsDetail(ox: IOSOxfordCatalog, slot: IOSOxfordSessionSlot) -> some View {
        let idx = min(max(0, studio.selectedTodaySliceIdx), max(0, slot.partSlices.count - 1))
        let slice = slot.partSlices[idx]
        let words = slice.sliceWordIds.compactMap { ox.byId[$0] }
        return IOSOxfordWordCardsColumnView(
            studio: studio, study: study, partId: slice.partId,
            heading: slice.displayTitle, subtitle: slice.situationVi,
            words: words, fullPartCount: slice.fullPartWordCount, isScheduledSession: true,
            hideMeanings: $hideMeanings, showExampleVi: $showExampleVi, revealedWordIds: $revealedWordIds,
            onNextSlice: idx + 1 < slot.partSlices.count ? { studio.selectedTodaySliceIdx = idx + 1 } : nil
        )
    }
}
