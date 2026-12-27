import SwiftUI

struct PracticeCourseTocSheet: View {
    @ObservedObject var progress: IOSAlfredProgressStore
    let onSelectLesson: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @AppStorage("vd2.settings.themeMode") private var themeMode: String = "system"
    @State private var selectedBook: Int = 1
    @State private var selectedUnitId: String = "ALL"
    @State private var query: String = ""

    var body: some View {
        let doc = IOSAlfredCatalog.load()
        let book = doc.books.first(where: { $0.bookNumber == selectedBook }) ?? doc.books.first
        let units = book?.units ?? []
        let filteredUnits = selectedUnitId == "ALL" ? units : units.filter { $0.id == selectedUnitId }
        let qNorm = Self.foldVi(query)

        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Picker("Cấp độ", selection: $selectedBook) {
                        ForEach(doc.books) { b in
                            let cnt = b.units.reduce(0) { $0 + $1.lessons.count }
                            Text("Cấp độ \(b.bookNumber) (\(cnt))").tag(b.bookNumber)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedBook) { _ in selectedUnitId = "ALL" }

                    Menu {
                        Button("Tất cả chương") { selectedUnitId = "ALL" }
                        ForEach(units) { u in
                            Button("Chương \(u.unitNumber): \(u.titleVi)") { selectedUnitId = u.id }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(selectedUnitId == "ALL" ? "Tất cả chương" : "Lọc chương")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .font(PracticeQuietTokens.font(size: 13.5, weight: .medium))
                        .foregroundStyle(PracticeQuietTokens.headingInk)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(PracticeQuietTokens.cardBg)
                        .clipShape(Capsule(style: .continuous))
                        .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(PracticeQuietTokens.mutedInk)
                    TextField(
                        "",
                        text: $query,
                        prompt: Text("Tìm bài học, trang sách, kỹ thuật...").foregroundColor(PracticeQuietTokens.mutedInk)
                    )
                        .font(PracticeQuietTokens.font(size: 14))
                        .foregroundStyle(PracticeQuietTokens.headingInk)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(PracticeQuietTokens.mutedInk)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(PracticeQuietTokens.cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                .padding(.horizontal, 16)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(filteredUnits) { unit in
                            let rows = unit.lessons.filter { l in
                                guard !qNorm.isEmpty else { return true }
                                let hay = Self.foldVi("\(l.lessonTag) \(l.titleVi) \(l.subtitleEn ?? "") \(l.pageLabel)")
                                return hay.contains(qNorm)
                            }
                            if !rows.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Chương \(unit.unitNumber) · \(unit.titleVi) (\(unit.pageRange))")
                                        .font(PracticeQuietTokens.font(size: 14, weight: .semibold))
                                        .foregroundStyle(PracticeQuietTokens.mutedInk)
                                        .padding(.horizontal, 4)

                                    ForEach(rows) { lesson in
                                        let isCur = lesson.id == progress.currentLessonId
                                        let isDone = progress.completedLessons.contains(lesson.id)
                                        Button {
                                            onSelectLesson(lesson.id)
                                            dismiss()
                                        } label: {
                                            HStack(spacing: 10) {
                                                Text("[\(lesson.pageLabel)]  \(lesson.lessonTag) · \(lesson.titleVi)")
                                                    .font(PracticeQuietTokens.font(size: 14.5, weight: isCur ? .semibold : .medium))
                                                    .foregroundStyle(isCur ? PracticeQuietTokens.goldSoftInk : PracticeQuietTokens.headingInk)
                                                    .multilineTextAlignment(.leading)
                                                Spacer(minLength: 8)
                                                if isDone {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundStyle(PracticeQuietTokens.okBorder)
                                                }
                                                Text("Mở bài ↗")
                                                    .font(PracticeQuietTokens.font(size: 12.5, weight: .semibold))
                                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                                    .background(isCur ? PracticeQuietTokens.gold : PracticeQuietTokens.subtleBg)
                                                    .foregroundStyle(isCur ? PracticeQuietTokens.darkInkOnGold : PracticeQuietTokens.headingInk)
                                                    .clipShape(Capsule(style: .continuous))
                                            }
                                            .padding(.horizontal, 14).padding(.vertical, 11)
                                            .background(isCur ? PracticeQuietTokens.goldSoft : PracticeQuietTokens.cardBg)
                                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(isCur ? PracticeQuietTokens.gold : PracticeQuietTokens.cardBorder, lineWidth: 1))
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(PracticeQuietTokens.creamBg)
            .navigationTitle("Mục lục Giáo trình Alfred")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                        .foregroundStyle(PracticeQuietTokens.headingInk)
                }
            }
            .preferredColorScheme(themeMode == "light" ? .light : (themeMode == "dark" ? .dark : nil))
            .onAppear {
                if let cur = IOSAlfredCatalog.findLesson(progress.currentLessonId) {
                    selectedBook = cur.book.bookNumber
                }
            }
        }
    }

    private static func foldVi(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
