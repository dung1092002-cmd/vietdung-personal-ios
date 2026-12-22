import SwiftUI

struct DictionaryAndPapersView: View {
    @ObservedObject var study: StandaloneSeedStore

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tabMode: Int = 0 // 0: Cambridge Dictionary, 1: 39 Scientific Papers
    @State private var searchText: String = ""
    @State private var selectedWord: SeedVocabWord?
    @State private var selectedPaperIndex: Int = 0
    @State private var showPaperTranslation: Bool = true

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                Picker("Chuyên mục", selection: $tabMode) {
                    Text("Từ điển Anh – Việt (\(study.allDictionaryWords.count))").tag(0)
                    Text("Bài báo khoa học (\(study.papers.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .onChange(of: tabMode) { _ in AppllamaHaptics.selection() }

                if tabMode == 0 {
                    dictionarySection
                } else {
                    scientificPapersSection(isRegular: isRegular)
                }
            }
            .appllamaReadableColumn(isRegular: isRegular, maxWidth: 980)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle(tabMode == 0 ? "Từ điển Cambridge" : "Bài báo khoa học")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: tabMode == 0 ? "Nhập từ tiếng Anh hoặc nghĩa tiếng Việt..." : "Lọc tiêu đề bài báo khoa học..."
        )
        .sheet(item: $selectedWord) { w in
            CambridgeWordSheet(word: w)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var dictionarySection: some View {
        let suggestions = study.suggestWords(query: searchText, limit: 45)
        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            if !searchText.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions.prefix(10)) { item in
                            Button {
                                AppllamaHaptics.selection()
                                selectedWord = item
                            } label: {
                                Text("\(item.term) \(item.ipa)")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(AppllamaTokens.Semantic.surfaceElevated)
                                    .clipShape(Capsule(style: .continuous))
                                    .overlay(Capsule(style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if suggestions.isEmpty {
                AppllamaEmptyStateCard(
                    icon: "magnifyingglass",
                    title: "Không tìm thấy từ phù hợp",
                    detail: "Thử nhập gốc từ tiếng Anh ngắn hơn hoặc từ khóa tiếng Việt.",
                    ctaTitle: "Xóa từ khóa"
                ) { searchText = "" }
            } else {
                LazyVStack(spacing: AppllamaTokens.Space.s12) {
                    ForEach(suggestions) { w in
                        HStack(alignment: .top, spacing: AppllamaTokens.Space.s12) {
                            Button {
                                AppllamaHaptics.selection()
                                selectedWord = w
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(w.term).font(.headline)
                                        Text(w.ipa).font(.subheadline).foregroundStyle(.secondary)
                                        Text(w.cefr)
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 7).padding(.vertical, 2)
                                            .background(AppllamaTokens.Semantic.surfaceSubtle)
                                            .clipShape(Capsule(style: .continuous))
                                    }
                                    Text("\(w.pos) • \(w.meaningVi)")
                                        .font(.subheadline.weight(.semibold))
                                        .multilineTextAlignment(.leading)
                                    Text(w.detailedExplanation)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                AppllamaSpeechService.shared.speakEnglish(w.term)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill").frame(width: 34, height: 34)
                            }
                            .buttonStyle(.bordered)
                        }
                        .appllamaCard()
                    }
                }
            }
        }
    }

    private func scientificPapersSection(isRegular: Bool) -> some View {
        let filteredPapers = searchText.trimmingCharacters(in: .whitespaces).isEmpty
            ? study.papers
            : study.papers.filter {
                $0.titleEn.localizedCaseInsensitiveContains(searchText) ||
                $0.titleVi.localizedCaseInsensitiveContains(searchText) ||
                $0.category.localizedCaseInsensitiveContains(searchText)
            }

        return VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
            if filteredPapers.isEmpty {
                AppllamaEmptyStateCard(icon: "doc.text.magnifyingglass", title: "Không có bài báo khớp bộ lọc",
                                       detail: "Xóa bộ lọc tìm kiếm để xem đủ 39 công trình nghiên cứu song ngữ.")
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
                                if let hit = study.lookupTappedToken(g.term) { selectedWord = hit }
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
