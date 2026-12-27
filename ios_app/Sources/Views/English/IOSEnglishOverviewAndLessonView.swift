import SwiftUI

/// Overview & Lesson Shell header for the 5-Tab English Studio on iPadOS & iPhone.
struct IOSEnglishOverviewAndLessonView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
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

    private var overviewContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            AppllamaHeroBanner(
                eyebrow: "NGÀY \(curDay) / 360 · \(lesson?.phaseTitle ?? "GIAI ĐOẠN 1")",
                icon: "graduationcap.fill",
                title: lesson?.title ?? "Lộ trình Tiếng Anh Học thuật Cambridge & Oxford",
                subtitle: lesson?.goal ?? "Hoàn thành ngữ pháp, mẫu câu vai trò S–V–C, từ vựng Oxford theo chủ đề và IELTS.",
                actionTitle: "Vào bài học →",
                onAction: { studio.activeTab = IOSEnglishTabId.lesson }
            )

            StudyActivityChartCard(study: study, pianoTakes: piano.history)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Kế hoạch hôm nay (50 bài tập)").font(.headline)
                    planRow("Ngữ pháp & Mẫu câu 40 câu", icon: "graduationcap") { studio.lessonSection = 1; studio.activeTab = IOSEnglishTabId.lesson }
                    planRow("Từ vựng Oxford 34 Chủ đề", icon: "book.closed") { studio.activeTab = IOSEnglishTabId.vocab }
                    planRow("Tra cứu Từ điển Anh–Việt", icon: "character.book.closed") { studio.activeTab = IOSEnglishTabId.dictionary }
                    planRow("IELTS Reading & Writing Task 1/2", icon: "chart.bar.doc.horizontal") { studio.activeTab = IOSEnglishTabId.ielts }
                }
                .appllamaCard()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Lộ trình 360 ngày (4 Giai đoạn)").font(.headline)
                    stageJumpRow("Giai đoạn 1 · Nền tảng A1–A2 (Ngày 1–90)", startDay: 1)
                    stageJumpRow("Giai đoạn 2 · Giao tiếp & Học thuật B1 (Ngày 91–180)", startDay: 91)
                    stageJumpRow("Giai đoạn 3 · Tăng tốc IELTS B2 (Ngày 181–270)", startDay: 181)
                    stageJumpRow("Giai đoạn 4 · Làm chủ Band 7.0+ (Ngày 271–360)", startDay: 271)
                }
                .appllamaCard()
            }
        }
    }

    private func planRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: icon).font(.subheadline.weight(.medium))
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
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
                Circle().fill(active ? EnglishStudioIosTokens.goldAccent : Color.secondary.opacity(0.35)).frame(width: 9, height: 9)
                Text(label).font(.caption.weight(active ? .bold : .regular))
                Spacer()
                if active { Text("Đang học").font(.caption2.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk) }
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    private var lessonWorkspaceShell: some View {
        let sections = ["Ngữ pháp", "Từ và mẫu câu", "Nghe", "Nói", "Đọc", "Viết"]
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button { study.selectDay(curDay - 1) } label: { Image(systemName: "chevron.left") }.buttonStyle(.bordered).disabled(curDay <= 1)
                    Text("Ngày \(curDay) / 360").font(.subheadline.weight(.bold)).appllamaTabular()
                    Button { study.selectDay(curDay + 1) } label: { Image(systemName: "chevron.right") }.buttonStyle(.bordered).disabled(curDay >= 360)
                    Text(lesson?.standardTag ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    let done = study.progress.completedEnglishDays.contains(curDay)
                    Button(done ? "✓ Đã xong" : "Hoàn thành") { study.markEnglishDayComplete(curDay) }
                        .font(.caption.weight(.bold)).buttonStyle(.borderedProminent)
                }
                Text(lesson?.title ?? "").font(.title3.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(0..<sections.count, id: \.self) { idx in
                            let sel = studio.lessonSection == idx
                            Button(sections[idx]) { studio.lessonSection = idx }
                                .font(.caption.weight(sel ? .bold : .medium))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(sel ? EnglishStudioIosTokens.navyPrimary : AppllamaTokens.Semantic.surfaceSubtle)
                                .foregroundStyle(sel ? Color.white : Color.primary)
                                .clipShape(Capsule())
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .appllamaCard(padding: 12)

            IOSEnglishLessonSectionsView(studio: studio, study: study)
        }
    }
}
