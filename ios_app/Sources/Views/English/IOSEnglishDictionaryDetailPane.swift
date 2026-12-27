import SwiftUI

/// Right-hand detail & sense-specific review card pane for the standalone Dictionary tab (Aa-scaled, non-clipping actions).
struct IOSEnglishDictionaryDetailPane: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared
    @Binding var inputBox: String

    var body: some View {
        if let entry = studio.dictSelectedEntry {
            populatedEntryDetail(entry)
        } else {
            notFoundSuggestionCard
        }
    }

    private func populatedEntryDetail(_ entry: IOSDictionaryEntry) -> some View {
        let isFav = studio.dictState.favoriteTerms.contains { $0.caseInsensitiveCompare(entry.term) == .orderedSame }
        return VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top) {
                    entryHeaderInfo(entry)
                    Spacer()
                    favoriteButton(entry: entry, isFav: isFav)
                }
                VStack(alignment: .leading, spacing: 8) {
                    entryHeaderInfo(entry)
                    favoriteButton(entry: entry, isFav: isFav)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                ipaRow(label: "Anh–Anh (UK)", ipa: entry.ukIpa, buttonTitle: "🔊 Giọng UK") {
                    AppllamaSpeechService.shared.speakUk(entry.term)
                }
                ipaRow(label: "Anh–Mỹ (US)", ipa: entry.usIpa, buttonTitle: "🔊 Giọng US") {
                    AppllamaSpeechService.shared.speakUs(entry.term)
                }
            }
            .appllamaSubPanel()

            ForEach(entry.senses) { s in
                senseCard(entry: entry, sense: s)
            }
        }
        .appllamaCard()
    }

    private func entryHeaderInfo(_ entry: IOSDictionaryEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.term)
                    .font(fontScale.font(.heroWord, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                if !entry.primaryCefr.isEmpty {
                    Text(entry.primaryCefr)
                        .font(fontScale.font(.meta, weight: .bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(EnglishStudioIosTokens.cefrBadgeBg)
                        .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                        .clipShape(Capsule())
                }
                Text(entry.posSummary)
                    .font(fontScale.font(.subbody))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
            Text("\(studio.dictResponse?.matchNoteVi ?? "") · Tra cứu không tự đánh dấu đã nhớ thẻ.")
                .font(fontScale.font(.meta))
                .foregroundStyle(EnglishStudioIosTokens.mutedInk)
        }
    }

    private func favoriteButton(entry: IOSDictionaryEntry, isFav: Bool) -> some View {
        Button(isFav ? "★ Đã thích" : "☆ Yêu thích") { studio.toggleDictFavorite(entry.term) }
            .font(fontScale.font(.meta, weight: .semibold))
            .buttonStyle(.bordered)
    }

    private func ipaRow(label: String, ipa: String, buttonTitle: String, action: @escaping () -> Void) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                Text(label).font(fontScale.font(.meta, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.mutedInk).frame(minWidth: 96, alignment: .leading)
                Text(ipa.isEmpty ? "—" : ipa).font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                Button(buttonTitle, action: action).font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("\(label): \(ipa.isEmpty ? "—" : ipa)").font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                Button(buttonTitle, action: action).font(fontScale.font(.meta)).buttonStyle(.bordered)
            }
        }
    }

    private func senseCard(entry: IOSDictionaryEntry, sense s: IOSDictionarySense) -> some View {
        let savedKey = "\(entry.term.lowercased())__\(s.pos.lowercased())__\(s.senseNumber)"
        let isSaved = studio.dictState.savedSenseCards.contains { $0.cardKey == savedKey }
        let posHighlighted = !studio.dictHighlightPos.isEmpty && s.pos.localizedCaseInsensitiveContains(studio.dictHighlightPos)
        let saveLabel = isSaved ? "✓ Đã lưu Nghĩa \(s.senseNumber)" : "+ Lưu Nghĩa \(s.senseNumber) vào danh sách ôn"

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Nghĩa \(s.senseNumber) · \(s.posVi)")
                    .font(fontScale.font(.meta, weight: .bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(EnglishStudioIosTokens.cefrBadgeBg)
                    .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                if !s.cefr.isEmpty {
                    Text("CEFR \(s.cefr)")
                        .font(fontScale.font(.meta, weight: .semibold))
                        .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                }
            }
            Text(s.meaningVi)
                .font(fontScale.font(.cardTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
                .fixedSize(horizontal: false, vertical: true)
            if !s.defEn.isEmpty {
                Text("Định nghĩa Anh–Anh: \(s.defEn)")
                    .font(fontScale.font(.subbody))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
            }
            if !s.exampleEn.isEmpty {
                Text(s.exampleEn)
                    .font(fontScale.font(.body, italic: true))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
                    .textSelection(.enabled)
                if !s.exampleVi.isEmpty {
                    Text(s.exampleVi)
                        .font(fontScale.font(.subbody))
                        .foregroundStyle(EnglishStudioIosTokens.mutedInk)
                }
            }
            if !s.collocations.isEmpty {
                Text("Cụm thường gặp: \(s.collocations.joined(separator: "  ·  "))")
                    .font(fontScale.font(.subbody, weight: .medium))
                    .foregroundStyle(EnglishStudioIosTokens.bodyInk)
            }

            // Never clip "+ Lưu Nghĩa X vào danh sách ôn" even at Aa 22 or Split View (Image 8 fix!)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    saveSenseButton(label: saveLabel, entry: entry, sense: s, isSaved: isSaved)
                    secondarySenseButtons(sense: s)
                }
                VStack(alignment: .leading, spacing: 8) {
                    saveSenseButton(label: saveLabel, entry: entry, sense: s, isSaved: isSaved)
                    HStack(spacing: 8) { secondarySenseButtons(sense: s) }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(posHighlighted ? EnglishStudioIosTokens.goldAccent : Color.clear, lineWidth: 1.5))
    }

    private func saveSenseButton(label: String, entry: IOSDictionaryEntry, sense: IOSDictionarySense, isSaved: Bool) -> some View {
        Button {
            studio.toggleSavedSense(entry: entry, sense: sense)
        } label: {
            Text(label)
                .font(fontScale.font(.meta, weight: .bold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(isSaved ? EnglishStudioIosTokens.primaryPillBg : EnglishStudioIosTokens.goldAccent)
                .foregroundStyle(isSaved ? EnglishStudioIosTokens.primaryPillInk : EnglishStudioIosTokens.goldCtaInk)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func secondarySenseButtons(sense s: IOSDictionarySense) -> some View {
        if !s.exampleEn.isEmpty {
            Button("🔊 Ví dụ") { AppllamaSpeechService.shared.speakUk(s.exampleEn) }
                .font(fontScale.font(.meta)).buttonStyle(.bordered)
        }
        if !s.topicPartId.isEmpty && !s.topicTitleVi.isEmpty {
            Button("Chủ đề: \(s.topicTitleVi) ↗") {
                studio.selectedTopicPartId = s.topicPartId
                studio.vocabSubMode = 1
                studio.activeTab = IOSEnglishTabId.vocab
            }
            .font(fontScale.font(.meta)).buttonStyle(.bordered)
        }
    }

    private var notFoundSuggestionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Không tìm thấy mục từ \"\(studio.dictQuery)\"")
                .font(fontScale.font(.cardTitle, weight: .bold))
                .foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text("Đã xóa kết quả cũ để tránh nhầm nghĩa. Dưới đây là các từ gần đúng có thật trong kho từ điển cục bộ:")
                .font(fontScale.font(.subbody))
                .foregroundStyle(EnglishStudioIosTokens.mutedInk)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                ForEach(studio.dictResponse?.suggestions ?? [], id: \.self) { sugg in
                    Button(sugg) {
                        inputBox = sugg
                        studio.runDictionarySearch(sugg, recordRecent: true)
                    }
                    .font(fontScale.font(.subbody, weight: .semibold))
                    .buttonStyle(.bordered)
                }
            }
        }
        .appllamaCard()
    }
}
