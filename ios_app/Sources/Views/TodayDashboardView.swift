import SwiftUI

struct TodayDashboardView: View {
    @ObservedObject var study: StandaloneSeedStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject var ledger: MobileLedgerStore
    @ObservedObject var sync: MobileSyncClient
    let openSection: (VietDungSection) -> Void
    let openCommand: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let isRegular = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: AppllamaTokens.Space.s16) {
                AppllamaHeroBanner(
                    eyebrow: "Không gian cá nhân độc lập",
                    icon: "sparkles",
                    title: "Ngày \(study.progress.currentDay)/360 • IELTS & Piano P-45B",
                    subtitle: study.activeEnglishLesson?.title ?? "Đang nạp lộ trình học thuật Oxford & Cambridge...",
                    actionTitle: "Học bài hôm nay",
                    onAction: { openSection(.english) }
                )

                StudyActivityChartCard(study: study, pianoTakes: piano.history)

                let columns = isRegular
                    ? [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]
                    : [GridItem(.flexible())]
                LazyVGrid(columns: columns, spacing: AppllamaTokens.Space.s16) {
                    summaryTile(
                        icon: "book.closed.fill",
                        title: "Tiếng Anh & Từ điển",
                        metric: "\(study.progress.completedEnglishDays.count)/360 ngày • \(study.progress.masteredTerms.count) từ thuộc",
                        detail: "3.000+ từ Oxford, 39 bài báo song ngữ & AI Cún chấm bài.",
                        cta: "Mở Tiếng Anh"
                    ) { openSection(.english) }

                    summaryTile(
                        icon: "pianokeys.inverse",
                        title: "Phòng tập Yamaha P-45B",
                        metric: "\(study.progress.completedPianoDays.count)/60 bài • \(piano.history.count) phiên ghi",
                        detail: midi.connectedSources.isEmpty
                            ? "Đàn cảm ứng sẵn sàng • Hỗ trợ USB CoreMIDI."
                            : "Đã kết nối USB: \(midi.connectedSources.joined(separator: ", "))",
                        cta: "Vào phòng đàn"
                    ) { openSection(.piano) }

                    summaryTile(
                        icon: "lock.shield.fill",
                        title: "Sổ thu chi cá nhân",
                        metric: ledger.isUnlocked
                            ? "Thu – Chi: \(Vnd(clamped: ledger.totalIncomeVnd - ledger.totalExpenseVnd).formattedVnd)"
                            : "Đang khóa bảo mật Face ID",
                        detail: "Tự động nhận thông báo ngân hàng qua Phím tắt iOS.",
                        cta: "Mở Sổ thu chi"
                    ) { openSection(.finance) }

                    summaryTile(
                        icon: "arrow.triangle.2.circlepath.circle.fill",
                        title: "Đồng bộ 3 thiết bị & AI",
                        metric: sync.isPairedOnce ? "Đã ghép PC 1 lần" : sync.selectedFolderName,
                        detail: sync.connectionStatus,
                        cta: "Cấu hình đồng bộ"
                    ) { openSection(.sync) }
                }
            }
            .appllamaReadableColumn(isRegular: isRegular)
        }
        .background(AppllamaTokens.Semantic.canvas)
        .navigationTitle("Hôm nay")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: openCommand) { Image(systemName: "magnifyingglass") }
                    .accessibilityLabel("Tìm nhanh")
            }
        }
    }

    private func summaryTile(icon: String, title: String, metric: String, detail: String, cta: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s12) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppllamaTokens.Semantic.accent)
            Text(metric).font(.headline).appllamaTabular()
            Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            Button(cta, action: action).font(.subheadline.weight(.semibold)).buttonStyle(.bordered)
        }
        .appllamaCard()
    }
}

struct QuickCommandSheet: View {
    @Binding var activeSection: VietDungSection
    @ObservedObject var study: StandaloneSeedStore
    @Environment(\.dismiss) private var dismiss
    @State private var query: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Đi nhanh tới phân hệ") {
                    ForEach(VietDungSection.allCases) { sec in
                        Button {
                            activeSection = sec; dismiss()
                        } label: {
                            Label(sec.shortLabel, systemImage: sec.symbol(selected: true))
                        }
                    }
                }
                if !query.isEmpty {
                    Section("Tra nhanh từ điển Cambridge") {
                        ForEach(study.suggestWords(query: query, limit: 10)) { w in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(w.term)  \(w.ipa)").font(.subheadline.weight(.semibold))
                                Text(w.meaningVi).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Gõ từ vựng hoặc lệnh nhanh...")
            .navigationTitle("Bảng lệnh nhanh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } } }
        }
    }
}
