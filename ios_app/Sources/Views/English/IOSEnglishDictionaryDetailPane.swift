import SwiftUI

/// Right-hand detail & sense-specific review card pane for the standalone Dictionary tab.
struct IOSEnglishDictionaryDetailPane: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(entry.term).font(.system(size: 28, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
                        if !entry.primaryCefr.isEmpty {
                            Text(entry.primaryCefr).font(.caption.weight(.bold))
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(EnglishStudioIosTokens.cefrBadgeBg)
                                .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                                .clipShape(Capsule())
                        }
                        Text(entry.posSummary).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Text("\(studio.dictResponse?.matchNoteVi ?? "") · Tra cứu không tự đánh dấu đã nhớ thẻ.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Button(isFav ? "★ Đã thích" : "☆ Yêu thích") { studio.toggleDictFavorite(entry.term) }
                    .font(.caption.weight(.semibold)).buttonStyle(.bordered)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("Anh–Anh (UK)").font(.caption.weight(.bold)).frame(width: 92, alignment: .leading)
                    Text(entry.ukIpa.isEmpty ? "—" : entry.ukIpa).font(.subheadline)
                    Button("🔊 Giọng UK") { AppllamaSpeechService.shared.speakUk(entry.term) }.font(.caption).buttonStyle(.bordered)
                }
                HStack(spacing: 10) {
                    Text("Anh–Mỹ (US)").font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(width: 92, alignment: .leading)
                    Text(entry.usIpa.isEmpty ? "—" : entry.usIpa).font(.subheadline)
                    Button("🔊 Giọng US") { AppllamaSpeechService.shared.speakUs(entry.term) }.font(.caption).buttonStyle(.bordered)
                }
            }
            .appllamaSubPanel()

            ForEach(entry.senses) { s in
                senseCard(entry: entry, sense: s)
            }
        }
        .appllamaCard()
    }

    private func senseCard(entry: IOSDictionaryEntry, sense s: IOSDictionarySense) -> some View {
        let savedKey = "\(entry.term.lowercased())__\(s.pos.lowercased())__\(s.senseNumber)"
        let isSaved = studio.dictState.savedSenseCards.contains { $0.cardKey == savedKey }
        let posHighlighted = !studio.dictHighlightPos.isEmpty && s.pos.localizedCaseInsensitiveContains(studio.dictHighlightPos)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Nghĩa \(s.senseNumber) · \(s.posVi)")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(EnglishStudioIosTokens.cefrBadgeBg)
                    .foregroundStyle(EnglishStudioIosTokens.cefrBadgeInk)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                if !s.cefr.isEmpty { Text("CEFR \(s.cefr)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
            }
            Text(s.meaningVi).font(.headline).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
            if !s.defEn.isEmpty { Text("Định nghĩa Anh–Anh: \(s.defEn)").font(.caption) }
            if !s.exampleEn.isEmpty {
                Text(s.exampleEn).font(.subheadline.italic()).textSelection(.enabled)
                if !s.exampleVi.isEmpty { Text(s.exampleVi).font(.caption).foregroundStyle(.secondary) }
            }
            if !s.collocations.isEmpty {
                Text("Cụm thường gặp: \(s.collocations.joined(separator: "  ·  "))").font(.caption.weight(.medium))
            }
            HStack(spacing: 8) {
                Button(isSaved ? "✓ Đã lưu Nghĩa \(s.senseNumber)" : "+ Lưu Nghĩa \(s.senseNumber) vào danh sách ôn") {
                    studio.toggleSavedSense(entry: entry, sense: s)
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderedProminent)
                if !s.exampleEn.isEmpty {
                    Button("🔊 Ví dụ") { AppllamaSpeechService.shared.speakUk(s.exampleEn) }.font(.caption).buttonStyle(.bordered)
                }
                if !s.topicPartId.isEmpty && !s.topicTitleVi.isEmpty {
                    Button("Chủ đề: \(s.topicTitleVi) ↗") {
                        studio.selectedTopicPartId = s.topicPartId
                        studio.vocabSubMode = 1
                        studio.activeTab = IOSEnglishTabId.vocab
                    }
                    .font(.caption).buttonStyle(.bordered)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppllamaTokens.Semantic.surfaceSubtle)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(posHighlighted ? EnglishStudioIosTokens.goldAccent : Color.clear, lineWidth: 1.5))
    }

    private var notFoundSuggestionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Không tìm thấy mục từ \"\(studio.dictQuery)\"")
                .font(.headline.weight(.bold)).foregroundStyle(EnglishStudioIosTokens.navyPrimary)
            Text("Đã xóa kết quả cũ để tránh nhầm nghĩa. Dưới đây là các từ gần đúng có thật trong kho từ điển cục bộ:")
                .font(.subheadline).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 115), spacing: 8)], spacing: 8) {
                ForEach(studio.dictResponse?.suggestions ?? [], id: \.self) { sugg in
                    Button(sugg) {
                        inputBox = sugg
                        studio.runDictionarySearch(sugg, recordRecent: true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                }
            }
        }
        .appllamaCard()
    }
}
