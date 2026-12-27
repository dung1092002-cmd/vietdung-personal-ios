import SwiftUI

/// Overview & Lesson Shell header for the 5-Tab English Studio (separating 360 curriculum goal from scheduled Oxford 30/40 quota).
struct IOSEnglishOverviewAndLessonView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    private var curDay: Int { study.progress.currentDay }
    private var lesson: SeedEnglishLesson? { study.activeEnglishLesson }

    var body: some View {
        if studio.activeTab == IOSEnglishTabId.overview {
            overviewContent
        } else {
            lessonWorkspaceShell
        }
    }

    /// Strips legacy hardcoded "Thuộc 10 từ Oxford..." from curriculum lesson goal so curriculum & Oxford 30/40 schedule never conflict.
    static func cleanCurriculumGoal(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else {
            return "Hoàn thành bài giảng ngữ pháp, mẫu câu vai trò S–V–C, bộ 40 câu ngữ pháp và 4 kỹ năng Nghe · Nói · Đọc · Viết."
        }
        var out = raw
        if let plusRange = out.range(of: "+") {
            let prefix = String(out[..<plusRange.lowerBound])
            if prefix.localizedCaseInsensitiveContains("Oxford") {
                out = String(out[plusRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        out = out.replacingOccurrences(of: "50 bài tập: 10 Từ vựng, ", with: "bộ 40 câu Ngữ pháp cùng bài tập ")
        out = out.replacingOccurrences(of: "10 từ Oxford", with: "từ vựng Oxford theo lịch")
        if let first = out.first { out = String(first).uppercased() + out.dropFirst() }
        return out
    }

    private var oxfordLiveStatusLine: (title: String, badge: String) {
        let due = IOSOxfordSrsEngine.dueQueue(studio.oxfordCourse, todayVn: studio.todayVnKey).count
        guard studio.oxfordCourse.isActivated, let slot = studio.activeSessionSlot else {
            return ("Từ mới Oxford theo ngày (30 hoặc 40 từ/buổi)", "Chọn nhịp →")
        }
        let totalSess = max(1, studio.oxfordSchedule.count)
        if slot.isReviewOnly {
            return ("Từ vựng Oxford · Buổi \(slot.sessionNumber)/\(totalSess) (Chuyên ôn)", "\(due) thẻ hạn →")
        }
        let done = slot.newWordIds.filter { studio.oxfordCourse.cards[$0] != nil }.count
        return ("Từ mới Oxford · Buổi \(slot.sessionNumber)/\(totalSess) (\(done)/\(slot.newWordIds.count) từ mới · \(due) ôn)", done < slot.newWordIds.count ? "Tiếp tục →" : "Xem buổi →")
    }

    private var overviewContent: some View {
        let oxLine = oxfordLiveStatusLine
        return VStack(alignment: .leading, spacing: 14) {
            AppllamaHeroBanner(
                eyebrow: "NGÀY \(curDay) / 360 · \(lesson?.phaseTitle ?? "GIAI ĐOẠN 1")",
                icon: "graduationcap.fill",
                title: lesson?.title ?? "Lộ trình Tiếng Anh Học thuật Cambridge & Oxford",
                subtitle: Self.cleanCurriculumGoal(lesson?.goal),
                actionTitle: "Vào bài học →",
                onAction: { studio.activeTab = IOSEnglishTabId.lesson }
            )

            oxfordQuickBanner(line: oxLine)
            StudyActivityChartCard(study: study, pianoTakes: piano.history)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 12)], spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Kế hoạch hôm nay")
                        .font(fontScale.font(.cardTitle, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    planRow("Ngữ pháp & Mẫu câu (40 câu Ngày \(curDay))", icon: "graduationcap") {
                        studio.lessonSection = 1; studio.activeTab = IOSEnglishTabId.lesson
                    }
                    planRow(oxLine.title, icon: "calendar.badge.clock") {
                        studio.openOxfordTodayFromOverview()
                    }
                    planRow("Tra cứu Từ điển Anh–Việt & Việt–Anh", icon: "character.book.closed") {
                        studio.activeTab = IOSEnglishTabId.dictionary
                    }
                    planRow("IELTS Reading & Writing Task 1 / Task 2", icon: "chart.bar.doc.horizontal") {
                        studio.activeTab = IOSEnglishTabId.ielts
                    }
                }
                .appllamaCard()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Lộ trình 360 ngày (4 Giai đoạn)")
                        .font(fontScale.font(.cardTitle, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    stageJumpRow("Giai đoạn 1 · Nền tảng A1–A2 (Ngày 1–90)", startDay: 1)
                    stageJumpRow("Giai đoạn 2 · Giao tiếp & Học thuật B1 (Ngày 91–180)", startDay: 91)
                    stageJumpRow("Giai đoạn 3 · Tăng tốc IELTS B2 (Ngày 181–270)", startDay: 181)
                    stageJumpRow("Giai đoạn 4 · Làm chủ Band 7.0+ (Ngày 271–360)", startDay: 271)
                }
                .appllamaCard()
            }
        }
    }

    private func oxfordQuickBanner(line: (title: String, badge: String)) -> some View {
        Button { studio.openOxfordTodayFromOverview() } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    Label(line.title, systemImage: "sparkles.rectangle.stack.fill")
                        .font(fontScale.font(.subbody, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
                    Spacer()
                    oxfordCtaChip(line.badge)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Label(line.title, systemImage: "sparkles.rectangle.stack.fill")
                        .font(fontScale.font(.subbody, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.warmBannerInk)
                    oxfordCtaChip(line.badge)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(EnglishStudioIosTokens.warmBannerBg)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(EnglishStudioIosTokens.warmBannerBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func oxfordCtaChip(_ text: String) -> some View {
        Text(text)
            .font(fontScale.font(.meta, weight: .bold))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(EnglishStudioIosTokens.goldAccent)
            .foregroundStyle(EnglishStudioIosTokens.goldCtaInk)
            .clipShape(Capsule())
    }

    private func planRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: icon)
                    .font(fontScale.font(.subbody, weight: .medium))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func stageJumpRow(_ label: String, startDay: Int) -> some View {
        let active = curDay >= startDay && curDay < startDay + 90
        return Button {
            study.selectDay(startDay)
            studio.activeTab = IOSEnglishTabId.lesson
        } label: {
            HStack {
                Circle().fill(active ? EnglishStudioIosTokens.goldAccent : EnglishStudioIosTokens.mutedInk.opacity(0.45)).frame(width: 9, height: 9)
                Text(label)
                    .font(fontScale.font(.subbody, weight: active ? .bold : .regular))
                    .foregroundStyle(active ? EnglishStudioIosTokens.titleInk : EnglishStudioIosTokens.bodyInk)
                Spacer()
                if active {
                    Text("Đang học")
                        .font(fontScale.font(.meta, weight: .bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(EnglishStudioIosTokens.cefrBadgeBg)
                        .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                        .clipShape(Capsule())
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var lessonWorkspaceShell: some View {
        let sections = ["Ngữ pháp", "Từ và mẫu câu", "Nghe", "Nói", "Đọc", "Viết"]
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button { study.selectDay(curDay - 1) } label: { Image(systemName: "chevron.left") }.buttonStyle(.bordered).disabled(curDay <= 1)
                    Text("Ngày \(curDay) / 360")
                        .font(fontScale.font(.subbody, weight: .bold))
                        .foregroundStyle(EnglishStudioIosTokens.titleInk)
                        .appllamaTabular()
                    Button { study.selectDay(curDay + 1) } label: { Image(systemName: "chevron.right") }.buttonStyle(.bordered).disabled(curDay >= 360)
                    Text(lesson?.standardTag ?? "")
                        .font(fontScale.font(.meta))
                        .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        .lineLimit(1)
                    Spacer()
                    let done = study.progress.completedEnglishDays.contains(curDay)
                    Button(done ? "✓ Đã xong" : "Hoàn thành") { study.markEnglishDayComplete(curDay) }
                        .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                }
                Text(lesson?.title ?? "")
                    .font(fontScale.font(.sectionTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(0..<sections.count, id: \.self) { idx in
                            let sel = studio.lessonSection == idx
                            Button(sections[idx]) { studio.lessonSection = idx }
                                .font(fontScale.font(.meta, weight: sel ? .bold : .medium))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(sel ? EnglishStudioIosTokens.primaryPillBg : AppllamaTokens.Semantic.surfaceSubtle)
                                .foregroundStyle(sel ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.titleInk)
                                .clipShape(Capsule())
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .appllamaCard(padding: 12)

            oxfordQuickBanner(line: oxfordLiveStatusLine)
            IOSEnglishLessonSectionsView(studio: studio, study: study)
        }
    }
}
