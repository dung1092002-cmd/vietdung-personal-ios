import SwiftUI

/// Sidebar Dictionary & 39 Bilingual Scientific Papers Hub (shares unified offline Dictionary engine).
struct DictionaryAndPapersView: View {
    @ObservedObject var study: StandaloneSeedStore

    @Environment(\.horizontalSizeClass) private var sizeClass
    @StateObject private var studio = IOSEnglishStudioCoordinator()
    @State private var tabMode: Int = 0 // 0: Full Offline Dictionary, 1: 39 Scientific Papers
    @State private var paperQuery: String = ""
    @State private var selectedPaperIndex: Int = 0
    @State private var showPaperTranslation: Bool = true

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                Picker("Chuyên mục", selection: $tabMode) {
                    Text("Từ điển Anh – Việt & Việt – Anh").tag(0)
                    Text("Bài báo khoa học (\(study.papers.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .onChange(of: tabMode) { _ in AppllamaHaptics.selection() }

                if tabMode == 0 {
                    IOSEnglishDictionaryTabView(studio: studio, study: study, isRegular: isRegular)
                } else {
                    scientificPapersSection(isRegular: isRegular)
                }
            }
            .padding(.horizontal, isRegular ? 20 : 12)
            .padding(.vertical, 12)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle(tabMode == 0 ? "Từ điển" : "Bài báo khoa học")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            studio.warmUpIfNeeded(legacyEssays: study.progress.savedEssays)
        }
    }

    private func scientificPapersSection(isRegular: Bool) -> some View {
        let filteredPapers = paperQuery.trimmingCharacters(in: .whitespaces).isEmpty
            ? study.papers
            : study.papers.filter {
                $0.titleEn.localizedCaseInsensitiveContains(paperQuery) ||
                $0.titleVi.localizedCaseInsensitiveContains(paperQuery) ||
                $0.category.localizedCaseInsensitiveContains(paperQuery)
            }

        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
            TextField("Lọc tiêu đề bài báo khoa học...", text: $paperQuery)
                .textFieldStyle(.roundedBorder)

            if filteredPapers.isEmpty {
                AppllamaEmptyStateCard(
                    icon: "doc.text.magnifyingglass",
                    title: "Không có bài báo khớp bộ lọc",
                    detail: "Xóa bộ lọc tìm kiếm để xem đủ 39 công trình nghiên cứu song ngữ."
                )
            } else {
                let idx = min(max(0, selectedPaperIndex), filteredPapers.count - 1)
                let paper = filteredPapers[idx]

                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
                    Picker("Chọn bài báo", selection: $selectedPaperIndex) {
                        ForEach(0..<filteredPapers.count, id: \.self) { i in
                            Text("[\(filteredPapers[i].id)] \(filteredPapers[i].titleVi.prefix(46))").tag(i)
                        }
                    }
                    Toggle("Song ngữ Anh – Việt (tắt để chỉ đọc bản gốc tiếng Anh)", isOn: $showPaperTranslation)
                        .font(.subheadline.weight(.semibold))
                }
                .appllamaCard()

                VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
                    Label(paper.journal, systemImage: "building.columns")
                        .font(.caption.weight(.semibold)).foregroundStyle(AppllamaTokens.Semantic.accent)
                    Text(paper.titleEn)
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .textSelection(.enabled)
                    if showPaperTranslation {
                        Text(paper.titleVi).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .appllamaCard()

                let count = max(paper.paragraphsEn.count, paper.paragraphsVi.count)
                ForEach(0..<count, id: \.self) { pIdx in
                    let en = pIdx < paper.paragraphsEn.count ? paper.paragraphsEn[pIdx] : ""
                    let vi = pIdx < paper.paragraphsVi.count ? paper.paragraphsVi[pIdx] : ""
                    if isRegular && showPaperTranslation {
                        HStack(alignment: .top, spacing: AppllamaTokens.Space.s16) {
                            Text(en).font(.subheadline).lineSpacing(4).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            Divider()
                            Text(vi).font(.subheadline).lineSpacing(4).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .appllamaCard()
                    } else {
                        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
                            Text(en).font(.subheadline).lineSpacing(4).textSelection(.enabled)
                            if showPaperTranslation && !vi.isEmpty {
                                Divider()
                                Text(vi).font(.subheadline).lineSpacing(3).foregroundStyle(.secondary)
                            }
                        }
                        .appllamaCard()
                    }
                }

                if !paper.glossary.isEmpty {
                    VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
                        Label("Thuật ngữ học thuật trọng tâm trong bài", systemImage: "list.bullet.rectangle")
                            .font(.subheadline.weight(.semibold))
                        ForEach(paper.glossary, id: \.term) { g in
                            Button {
                                tabMode = 0
                                studio.runDictionarySearch(g.term, recordRecent: true)
                            } label: {
                                HStack {
                                    Text(g.term).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(g.meaningVi).font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .appllamaCard()
                }
            }
        }
    }
}
