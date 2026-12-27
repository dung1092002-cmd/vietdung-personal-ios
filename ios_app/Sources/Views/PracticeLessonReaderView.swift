import SwiftUI

struct PracticeLessonReaderView: View {
    let book: IOSAlfredBook
    let unit: IOSAlfredUnit
    let lesson: IOSAlfredLesson
    let containerWidth: CGFloat
    @ObservedObject var progress: IOSAlfredProgressStore
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var player: ExpressiveScorePlayer
    @Binding var activeSectionKey: String
    @Binding var tocRailCollapsed: Bool
    let onOpenCourseToc: () -> Void
    let onCollapseReader: () -> Void
    let onStepLesson: (Int) -> Void
    let onPracticePieceOnPiano: (IOSAlfredPieceSpec) -> Void
    let onOpenWaterfall: (CompiledPianoScore) -> Void
    let onOpenFullscreenSheet: (IOSPianoLibraryEntry) -> Void

    @State private var showRawBookSheet: Bool = false
    @State private var zoomTarget: PracticePlateZoomTarget? = nil

    private var sections: [(num: String, title: String, key: String, anchor: String)] {
        var list: [(String, String, String, String)] = []
        var n = 1
        list.append((String(format: "%02d", n), "Lý thuyết", "theory", "sec_theory"))
        let hasExtraIllus = lesson.hasPairedBlockPlates
            || (lesson.isKeyboardMapLesson && !(lesson.illustrationPlate ?? "").isEmpty)
            || (!lesson.isKeyboardMapLesson && !(lesson.diagrams ?? []).isEmpty)
        if hasExtraIllus { n += 1; list.append((String(format: "%02d", n), "Minh họa", "illustration", "sec_illustration")) }
        if !(lesson.pieces ?? []).isEmpty { n += 1; list.append((String(format: "%02d", n), "Thực hành bản nhạc", "practice_piece", "sec_practice_piece")) }
        if !(lesson.quizzes ?? []).isEmpty { n += 1; list.append((String(format: "%02d", n), "Bài tập tương tác", "quiz", "sec_quiz")) }
        return list
    }

    var body: some View {
        let narrowToc = containerWidth < 940
        let twoColWide = containerWidth >= 940
        let twoColQuiz = containerWidth >= 680

        VStack(spacing: 0) {
            navyHeader(narrowToc: narrowToc)
            ScrollViewReader { proxy in
                if narrowToc {
                    VStack(spacing: 0) {
                        narrowTocMenu(proxy: proxy)
                        Divider()
                        lessonScrollBody(twoColWide: twoColWide, twoColQuiz: twoColQuiz)
                    }
                } else {
                    HStack(spacing: 0) {
                        tocSidebar(proxy: proxy).frame(width: tocRailCollapsed ? 56 : 226)
                        Rectangle().fill(PracticeQuietTokens.cardBorder).frame(width: 1)
                        lessonScrollBody(twoColWide: twoColWide, twoColQuiz: twoColQuiz)
                    }
                }
            }
            footerBar
        }
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        .sheet(isPresented: $showRawBookSheet) { AlfredOriginalPagesSheet(lesson: lesson) }
        .sheet(item: $zoomTarget) { t in AlfredPlateZoomSheet(target: t) }
    }

    private func narrowTocMenu(proxy: ScrollViewProxy) -> some View {
        let cur = sections.first(where: { $0.key == activeSectionKey }) ?? sections[0]
        return Menu {
            ForEach(sections, id: \.key) { s in
                Button("\(s.num) — \(s.title)") {
                    activeSectionKey = s.key
                    withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(s.anchor, anchor: .top) }
                }
            }
        } label: {
            HStack {
                Text("Mục lục: \(cur.num) — \(cur.title)").font(PracticeQuietTokens.font(size: 14, weight: .medium)).foregroundStyle(PracticeQuietTokens.headingInk)
                Spacer()
                Image(systemName: "chevron.down").font(.caption).foregroundStyle(PracticeQuietTokens.headingInk)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(PracticeQuietTokens.subtleBg)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
            .padding(.horizontal, 14).padding(.vertical, 8)
        }
    }

    private func navyHeader(narrowToc: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "book.closed").font(.system(size: 17, weight: .semibold)).foregroundStyle(PracticeQuietTokens.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(lesson.lessonTag)  ·  \(lesson.titleVi)").font(PracticeQuietTokens.font(size: 18, weight: .semibold)).foregroundStyle(Color.white)
                Text("Cấp độ \(book.bookNumber)   /   Chương \(unit.unitNumber)   /   \(lesson.pageLabel)").font(PracticeQuietTokens.font(size: 13)).foregroundStyle(PracticeQuietTokens.silverOnNavy)
            }
            Spacer(minLength: 8)
            headerPill(narrowToc ? "Mục lục" : "Mục lục khóa", icon: "list.bullet", action: onOpenCourseToc)
            headerPill("Thu gọn", icon: "chevron.up", action: onCollapseReader)
        }
        .padding(.horizontal, 18).padding(.vertical, 11)
        .background(PracticeQuietTokens.navy)
    }

    private func headerPill(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(PracticeQuietTokens.font(size: 13.5, weight: .medium))
                .padding(.horizontal, 13).padding(.vertical, 7)
                .background(PracticeQuietTokens.glassOnNavy).foregroundStyle(Color.white)
                .clipShape(Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.glassBorder, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func tocSidebar(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if !tocRailCollapsed {
                    Text("Mục lục").font(PracticeQuietTokens.font(size: 15, weight: .semibold)).foregroundStyle(PracticeQuietTokens.headingInk)
                }
                Spacer()
                Button { withAnimation(.easeInOut(duration: 0.16)) { tocRailCollapsed.toggle() } } label: {
                    Image(systemName: tocRailCollapsed ? "chevron.right" : "chevron.left")
                        .font(.caption.weight(.bold)).foregroundStyle(PracticeQuietTokens.headingInk)
                        .frame(width: 28, height: 28).background(PracticeQuietTokens.subtleBg).clipShape(Circle())
                }.buttonStyle(.plain)
            }.padding(.bottom, 4)

            ForEach(Array(sections.enumerated()), id: \.element.key) { idx, s in
                let active = activeSectionKey == s.key
                Button {
                    activeSectionKey = s.key
                    withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(s.anchor, anchor: .top) }
                } label: {
                    if tocRailCollapsed {
                        Text("\(idx + 1)")
                            .font(PracticeQuietTokens.font(size: 13.5, weight: active ? .bold : .semibold))
                            .foregroundStyle(active ? PracticeQuietTokens.goldSoftInk : PracticeQuietTokens.headingInk).frame(width: 36, height: 36)
                            .background(active ? PracticeQuietTokens.goldSoft : PracticeQuietTokens.subtleBg).clipShape(Circle())
                            .overlay(Circle().stroke(active ? PracticeQuietTokens.gold : PracticeQuietTokens.cardBorder, lineWidth: 1))
                    } else {
                        HStack(alignment: .top, spacing: 10) {
                            Text(s.num).font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                                .foregroundStyle(active ? PracticeQuietTokens.goldBronze : PracticeQuietTokens.mutedInk).frame(width: 24, alignment: .leading)
                            Text(s.title).font(PracticeQuietTokens.font(size: 14, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? PracticeQuietTokens.goldSoftInk : PracticeQuietTokens.headingInk).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(active ? PracticeQuietTokens.goldSoft : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(active ? PracticeQuietTokens.rememberBorder : Color.clear, lineWidth: 1))
                    }
                }.buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(12).background(PracticeQuietTokens.cardBg)
    }

    private func lessonScrollBody(twoColWide: Bool, twoColQuiz: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PracticeLessonCardsView(lesson: lesson, isDesktopTwoCol: twoColWide, piano: piano, zoomTarget: $zoomTarget).id("sec_theory")

                if lesson.isKeyboardMapLesson, let pk = lesson.illustrationPlate, !pk.isEmpty {
                    PracticeLessonCardsView(lesson: lesson, isDesktopTwoCol: twoColWide, piano: piano, zoomTarget: $zoomTarget)
                        .borderlessPlate(plateKey: pk, title: lesson.titleVi, caption: lesson.illustrationAltVi ?? "")
                        .padding(twoColWide ? 24 : 18).background(PracticeQuietTokens.cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                        .id("sec_illustration")
                } else if !lesson.hasPairedBlockPlates && !lesson.isKeyboardMapLesson, let dgs = lesson.diagrams, !dgs.isEmpty {
                    VStack(spacing: 14) {
                        ForEach(Array(dgs.enumerated()), id: \.offset) { _, dg in PracticeDiagramCardView(spec: dg, piano: piano) }
                    }.id("sec_illustration")
                }

                if let pcs = lesson.pieces, !pcs.isEmpty {
                    VStack(spacing: 16) {
                        ForEach(pcs) { pc in
                            PracticePieceCardView(piece: pc, piano: piano, player: player, onPracticeOnVirtualPiano: onPracticePieceOnPiano, onOpenWaterfall: onOpenWaterfall, onOpenFullscreenSheet: onOpenFullscreenSheet)
                        }
                    }.id("sec_practice_piece")
                }

                if let qzs = lesson.quizzes, !qzs.isEmpty {
                    PracticeQuizSectionView(lesson: lesson, isTwoColumnQuiz: twoColQuiz, progress: progress, piano: piano).id("sec_quiz")
                }
            }
            .padding(.horizontal, twoColWide ? 24 : 16).padding(.top, 18).padding(.bottom, 48)
        }
        .background(PracticeQuietTokens.creamBg)
    }

    private var footerBar: some View {
        let isDone = progress.completedLessons.contains(lesson.id)
        return ViewThatFits(in: .horizontal) {
            HStack {
                footerBtn("←  Bài trước") { onStepLesson(-1) }
                Spacer()
                footerBtn("Xem sách gốc", icon: "book") { showRawBookSheet = true }
                doneBtn(isDone: isDone)
                Spacer()
                footerBtn("Bài tiếp  →") { onStepLesson(1) }
            }
            HStack {
                footerBtn("←  Bài trước") { onStepLesson(-1) }
                Spacer()
                doneBtn(isDone: isDone)
                Spacer()
                footerBtn("Bài tiếp  →") { onStepLesson(1) }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10).background(PracticeQuietTokens.cardBg)
        .overlay(alignment: .top) { Rectangle().fill(PracticeQuietTokens.cardBorder).frame(height: 1) }
    }

    private func footerBtn(_ label: String, icon: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.caption.weight(.semibold)) }
                Text(label)
            }
            .font(PracticeQuietTokens.font(size: 13.5, weight: .medium))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(PracticeQuietTokens.cardBg).foregroundStyle(PracticeQuietTokens.headingInk)
            .clipShape(Capsule(style: .continuous))
            .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func doneBtn(isDone: Bool) -> some View {
        Button { progress.toggleCompleted(lesson.id); AppllamaHaptics.selection() } label: {
            Text(isDone ? "✓  Đã hoàn thành" : "✓  Đánh dấu hoàn thành")
                .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(isDone ? PracticeQuietTokens.okBg : PracticeQuietTokens.gold)
                .foregroundStyle(isDone ? PracticeQuietTokens.okInk : PracticeQuietTokens.darkInkOnGold)
                .clipShape(Capsule(style: .continuous))
                .overlay(Capsule(style: .continuous).stroke(isDone ? PracticeQuietTokens.okBorder : Color.clear, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}
