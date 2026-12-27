import SwiftUI

/// IELTS Academic Reading Hub (34 Oxford Topics + Official IDP Full Tests & Rights Catalog).
struct IOSIeltsReadingWorkspaceView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    let isRegular: Bool

    @State private var hubTab: Int = 0
    @State private var isExamMode: Bool = false

    var body: some View {
        if let test = studio.activeReadingTest {
            IOSIeltsReadingStageView(studio: studio, test: test, isExamMode: isExamMode, isRegular: isRegular)
        } else {
            readingHubCatalog
        }
    }

    private var readingHubCatalog: some View {
        let cat = IOSIeltsReadingCatalog.shared
        cat.ensureLoaded()
        let ox = IOSOxfordCatalog.shared
        ox.ensureLoaded()

        return VStack(alignment: .leading, spacing: 12) {
            Picker("Kho bài đọc", selection: $hubTab) {
                Text("Đọc theo 34 Chủ đề").tag(0)
                Text("Đề chính thức (\(cat.officialItems.count))").tag(1)
                Text("Bản quyền & Lịch sử").tag(2)
            }
            .pickerStyle(.segmented)

            if hubTab == 0 {
                ForEach(ox.topics) { grp in
                    DisclosureGroup("\(grp.topicVi) (\(grp.parts.count) bài đọc · \(grp.totalWords) từ Oxford)") {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(grp.parts) { part in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(part.displayTitle)
                                            .font(fontScale.font(.subbody, weight: .semibold))
                                            .foregroundStyle(EnglishStudioIosTokens.titleInk)
                                        Text("\(part.situationVi) · \(part.wordIds.count) từ mới 100% trong bài")
                                            .font(fontScale.font(.meta))
                                            .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                                    }
                                    Spacer()
                                    Button("Học") { startReading(cat.makeTopicTest(partId: part.partId), exam: false) }
                                        .font(fontScale.font(.meta)).buttonStyle(.bordered)
                                    Button("Thi 20p") { startReading(cat.makeTopicTest(partId: part.partId), exam: true) }
                                        .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                                }
                                Divider()
                            }
                        }
                        .padding(.top, 6)
                    }
                    .font(fontScale.font(.subbody, weight: .semibold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                    .appllamaCard()
                }
            } else if hubTab == 1 {
                ForEach(cat.officialItems) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(item.LabelBadgeVi).font(fontScale.font(.meta, weight: .bold))
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(EnglishStudioIosTokens.cefrBadgeBg)
                                .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                                .clipShape(Capsule())
                            Text(item.Publisher).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                            Spacer()
                            Text("\(item.totalQuestions) câu · \(item.DurationMinutes)p")
                                .font(fontScale.font(.meta, monospaced: true)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
                        }
                        Text(item.Title).font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                        Text(item.SubtitleVi).font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                        if item.isPlayable {
                            HStack {
                                Button("Chế độ Học") { startReading(item, exam: false) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
                                Button("Thi thử tính giờ") { startReading(item, exam: true) }.font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
                            }
                        } else if let url = URL(string: item.SourceUrl), !item.SourceUrl.isEmpty {
                            Link("Mở nguồn chính thức (\(item.AccessRequirementVi)) ↗", destination: url)
                                .font(fontScale.font(.meta, weight: .semibold))
                        }
                    }
                    .appllamaCard()
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Lịch sử các lượt nộp Reading (\(studio.readingState.history.count) lượt — không ghi đè)")
                        .font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    if studio.readingState.history.isEmpty {
                        Text("Chưa có lượt nộp bài Reading nào.")
                            .font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    }
                    ForEach(studio.readingState.history) { h in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(h.title).font(fontScale.font(.subbody, weight: .semibold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                                Text("\(h.mode) · \(h.submittedIso)").font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                            }
                            Spacer()
                            Text("\(h.score)/\(h.total)").font(fontScale.font(.cardTitle, weight: .bold, monospaced: true)).foregroundStyle(AppllamaTokens.Semantic.positive)
                        }
                        Divider()
                    }
                }
                .appllamaCard()
            }
        }
    }

    private func startReading(_ item: IOSReadingTestItem?, exam: Bool) {
        guard let item else { return }
        isExamMode = exam
        let key = "\(item.TestId)__\(exam ? "EXAM" : "STUDY")"
        if studio.readingState.activeSessions[key] == nil || studio.readingState.activeSessions[key]?.isSubmitted == true {
            let dl = exam ? Date().timeIntervalSince1970 + Double(max(10, item.DurationMinutes) * 60) : nil
            studio.readingState.activeSessions[key] = IOSReadingInFlightSession(testId: item.TestId, isExamMode: exam, deadlineEpoch: dl)
            studio.saveReadingState()
        }
        studio.activeReadingTest = item
    }
}
