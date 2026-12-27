import SwiftUI

/// Unactivated Oxford 30/40 Pace Picker + Dedicated Due SRS Review Queue (separated from daily new words).
struct IOSOxfordPlanPickerPanelView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    var body: some View {
        let totalCore = IOSOxfordCatalog.shared.core3000.count
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Chọn lộ trình học Từ mới Oxford 3000 theo ngày & chủ đề")
                    .font(fontScale.font(.sectionTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                Text("Kho thực tế: \(totalCore) từ chuẩn A1–B2 (34 chủ đề · 329 phần tình huống ≤ 10 từ/phần, đủ IPA UK & US). Bạn có thể duyệt tự do ở mục 'Theo chủ đề' mà không tự kích hoạt lịch.")
                    .font(fontScale.font(.subbody))
                    .foregroundStyle(EnglishStudioIosTokens.mutedInk)
            }
            .appllamaCard()

            planCard(
                title: "Nhịp A — Đều sức 30 từ/buổi (Khuyên dùng)",
                subtitle: "Chu kỳ 7 buổi: 6 buổi × 30 từ mới + Buổi thứ 7 chuyên ôn tập (0 từ mới). Tổng 117 buổi.",
                cta: "Kích hoạt Nhịp A (30 từ/buổi) →", primary: true
            ) { studio.activateOxfordCourse(plan: .steady30, showMilestoneC: true, startLessonDay: study.progress.currentDay) }

            planCard(
                title: "Nhịp B — Tăng tốc 90 buổi (40 từ/buổi)",
                subtitle: "Chu kỳ 6 buổi: 5 buổi × 40 từ mới + Buổi thứ 6 chuyên ôn tập (0 từ mới). Hoàn thành đúng 90 buổi.",
                cta: "Kích hoạt Nhịp B (40 từ/buổi) →", primary: false
            ) { studio.activateOxfordCourse(plan: .sprint90, showMilestoneC: false, startLessonDay: study.progress.currentDay) }

            planCard(
                title: "Mốc C — Chặng 90 buổi đầu theo Nhịp A (2.340 từ)",
                subtitle: "Cùng nhịp 6 buổi × 30 từ + 1 buổi ôn như Nhịp A, chốt mốc 2.340 từ tại Buổi 90 rồi đi tiếp Buổi 91..117.",
                cta: "Kích hoạt Mốc C (90 buổi · 30 từ) →", primary: false
            ) { studio.activateOxfordCourse(plan: .steady30, showMilestoneC: true, startLessonDay: study.progress.currentDay) }
        }
    }

    private func planCard(title: String, subtitle: String, cta: String, primary: Bool, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
            Text(subtitle).font(fontScale.font(.subbody)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
            Button(action: action) {
                Text(cta)
                    .font(fontScale.font(.meta, weight: .bold))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(primary ? EnglishStudioIosTokens.goldAccent : EnglishStudioIosTokens.primaryPillBg)
                    .foregroundStyle(primary ? EnglishStudioIosTokens.goldCtaInk : EnglishStudioIosTokens.primaryPillInk)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .appllamaCard()
    }
}

struct IOSOxfordDueSrsPanelView: View {
    @ObservedObject var studio: IOSEnglishStudioCoordinator
    let dueCards: [IOSOxfordCardSrsState]
    @Binding var revealedWordIds: Set<String>
    @ObservedObject private var fontScale = IOSEnglishFontScaleStore.shared

    var body: some View {
        let ox = IOSOxfordCatalog.shared
        VStack(alignment: .leading, spacing: 12) {
            if dueCards.isEmpty {
                Text("✓ Hiện không có thẻ nào quá hạn hoặc đến hạn ôn hôm nay (\(studio.todayVnKey)). Bạn vẫn có thể học từ mới bình thường ở mục 'Từ mới theo ngày'.")
                    .font(fontScale.font(.body, weight: .semibold))
                    .foregroundStyle(AppllamaTokens.Semantic.positive)
                    .appllamaCard()
            } else {
                Text("Ôn thẻ đến hạn trên toàn kho: \(min(15, dueCards.count))/\(dueCards.count) thẻ ưu tiên")
                    .font(fontScale.font(.cardTitle, weight: .bold))
                    .foregroundStyle(EnglishStudioIosTokens.titleInk)
                ForEach(dueCards.prefix(15)) { card in
                    if let w = ox.byId[card.id] {
                        dueCardRow(card: card, w: w)
                    }
                }
            }
        }
    }

    private func dueCardRow(card: IOSOxfordCardSrsState, w: IOSOxfordWordEntry) -> some View {
        let shown = revealedWordIds.contains(w.id)
        return VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(w.term).font(fontScale.font(.heroWord, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    Text("Bậc \(card.stage)/6 · Hẹn \(card.dueDay)").font(fontScale.font(.meta)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
                    Spacer()
                    audioPair(w)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(w.term) · Bậc \(card.stage)/6 · Hẹn \(card.dueDay)").font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                    audioPair(w)
                }
            }
            Text("UK \(w.ukIpa)  ·  US \(w.usIpa.isEmpty ? "—" : w.usIpa)")
                .font(fontScale.font(.ipa)).foregroundStyle(EnglishStudioIosTokens.mutedInk)
            if shown {
                Text(w.meaningVi).font(fontScale.font(.cardTitle, weight: .bold)).foregroundStyle(EnglishStudioIosTokens.titleInk)
                Text(w.exampleEn).font(fontScale.font(.body, italic: true)).foregroundStyle(EnglishStudioIosTokens.bodyInk)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { dueActionButtons(wordId: w.id) }
                VStack(alignment: .leading, spacing: 6) { dueActionButtons(wordId: w.id) }
            }
        }
        .appllamaCard()
    }

    private func audioPair(_ w: IOSOxfordWordEntry) -> some View {
        HStack(spacing: 6) {
            Button("🇬🇧 UK") { AppllamaSpeechService.shared.speakUk(w.term) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
            Button("🇺🇸 US") { AppllamaSpeechService.shared.speakUs(w.term) }.font(fontScale.font(.meta)).buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private func dueActionButtons(wordId: String) -> some View {
        Button("✓ Nhớ chắc") { studio.gradeDueOxfordCard(wordId, grade: .goodUnprompted) }
            .font(fontScale.font(.meta, weight: .bold)).buttonStyle(.borderedProminent)
        Button("△ Hơi khó") { studio.gradeDueOxfordCard(wordId, grade: .hardUnprompted) }
            .font(fontScale.font(.meta)).buttonStyle(.bordered)
        Button("Xem nghĩa & Ôn lại ngày mai") {
            revealedWordIds.insert(wordId)
            studio.gradeDueOxfordCard(wordId, grade: .wrongOrPeeked)
        }
        .font(fontScale.font(.meta)).buttonStyle(.bordered)
    }
}
