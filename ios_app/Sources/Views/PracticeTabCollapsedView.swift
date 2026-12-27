import SwiftUI

struct PracticeTabCollapsedView: View {
    @ObservedObject var ear: IOSEarTrainingStore
    @ObservedObject var progress: IOSAlfredProgressStore
    @ObservedObject var piano: PianoPracticeEngine
    let isWide: Bool
    @Binding var mobileSubTab: Int
    let onOpenReader: () -> Void
    let onOpenToc: () -> Void

    var body: some View {
        let all = IOSAlfredCatalog.allLessons()
        let current = IOSAlfredCatalog.findLesson(progress.currentLessonId) ?? all.first
        VStack(alignment: .leading, spacing: 14) {
            if !isWide {
                Picker("Chế độ", selection: $mobileSubTab) {
                    Text("Luyện cảm âm").tag(0)
                    Text("Giáo trình Alfred").tag(1)
                }.pickerStyle(.segmented)
            }

            if isWide {
                GeometryReader { geo in
                    let gap: CGFloat = 16
                    let w = max(320, geo.size.width - gap)
                    HStack(alignment: .top, spacing: gap) {
                        earCard.frame(width: w * 0.46, height: geo.size.height)
                        alfredHeroCard(current: current, totalCount: all.count)
                            .frame(width: w * 0.54, height: geo.size.height)
                    }
                }
                .frame(minHeight: 238, maxHeight: 268)
            } else {
                if mobileSubTab == 0 {
                    earCard
                } else {
                    alfredHeroCard(current: current, totalCount: all.count)
                }
            }
        }
    }

    private var earCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("Luyện cảm âm", systemImage: "headphones")
                    .font(PracticeQuietTokens.font(size: 18, weight: .semibold))
                    .foregroundStyle(PracticeQuietTokens.headingInk)
                Spacer()
                Button("Đặt lại") { ear.resetStats() }
                    .font(PracticeQuietTokens.font(size: 12.5, weight: .medium))
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
            }

            HStack(spacing: 8) {
                ForEach(IOSEarDrillMode.allCases) { m in
                    let active = ear.mode == m
                    Button { ear.mode = m; AppllamaHaptics.selection() } label: {
                        Text(m.rawValue)
                            .font(PracticeQuietTokens.font(size: 13.5, weight: active ? .semibold : .medium))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(active ? PracticeQuietTokens.activePillBg : PracticeQuietTokens.cardBg)
                            .foregroundStyle(active ? PracticeQuietTokens.activePillInk : PracticeQuietTokens.headingInk)
                            .clipShape(Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).stroke(active ? PracticeQuietTokens.activePillBg : PracticeQuietTokens.cardBorder, lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    earKeyAndCountControls
                    Spacer(minLength: 4)
                    earReplayAndNextButtons
                }
                VStack(alignment: .leading, spacing: 8) {
                    earKeyAndCountControls
                    earReplayAndNextButtons
                }
            }

            if ear.mode != .melodyRecall && !ear.choices.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ear.choices, id: \.self) { c in
                            let right = ear.lastAnswered && c == ear.expectedChoice
                            Button { ear.submitChoice(c) } label: {
                                Text(c)
                                    .font(PracticeQuietTokens.font(size: 13, weight: right ? .semibold : .medium))
                                    .padding(.horizontal, 11).padding(.vertical, 6)
                                    .background(right ? PracticeQuietTokens.gold : PracticeQuietTokens.subtleBg)
                                    .foregroundStyle(right ? PracticeQuietTokens.darkInkOnGold : PracticeQuietTokens.headingInk)
                                    .clipShape(Capsule(style: .continuous))
                            }.buttonStyle(.plain).disabled(ear.lastAnswered)
                        }
                    }
                }
            }

            Text(ear.feedback)
                .font(PracticeQuietTokens.font(size: 13.5))
                .foregroundStyle(PracticeQuietTokens.mutedInk)
                .lineLimit(2)

            Spacer(minLength: 0)
            Divider()
            HStack {
                statItem("Chuỗi đúng", "\(ear.streak)")
                Spacer()
                statItem("Kỷ lục", "\(ear.bestStreak)")
                Spacer()
                statItem("Chính xác", "\(ear.accuracyPercent)%")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
    }

    private var earKeyAndCountControls: some View {
        HStack(spacing: 10) {
            Text("Giọng \(ear.keyName)")
                .font(PracticeQuietTokens.font(size: 14, weight: .semibold))
                .foregroundStyle(PracticeQuietTokens.headingInk)
            if ear.mode == .melodyRecall {
                Menu {
                    ForEach([3, 4, 5], id: \.self) { n in Button("\(n) nốt") { ear.noteCount = n } }
                } label: {
                    HStack(spacing: 4) {
                        Text("\(ear.noteCount) nốt")
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .foregroundStyle(PracticeQuietTokens.headingInk)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(PracticeQuietTokens.subtleBg)
                    .clipShape(Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                }
            }
        }
    }

    private var earReplayAndNextButtons: some View {
        HStack(spacing: 8) {
            Button { ear.playPrompt(engine: piano) } label: {
                Label("Nghe lại mẫu", systemImage: "play.fill")
                    .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(PracticeQuietTokens.gold)
                    .foregroundStyle(PracticeQuietTokens.darkInkOnGold)
                    .clipShape(Capsule(style: .continuous))
            }.buttonStyle(.plain)

            Button { ear.nextQuestion(playAudio: true, engine: piano) } label: {
                Label("Câu mới", systemImage: "arrow.clockwise")
                    .font(PracticeQuietTokens.font(size: 13.5, weight: .medium))
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 11).padding(.vertical, 7)
                    .background(PracticeQuietTokens.cardBg)
                    .foregroundStyle(PracticeQuietTokens.headingInk)
                    .clipShape(Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
            }.buttonStyle(.plain)
        }
    }

    private func statItem(_ label: String, _ val: String) -> some View {
        HStack(spacing: 5) {
            Text(label).font(PracticeQuietTokens.font(size: 13)).foregroundStyle(PracticeQuietTokens.mutedInk)
            Text(val).font(PracticeQuietTokens.font(size: 14, weight: .bold)).foregroundStyle(PracticeQuietTokens.goldBronze).appllamaTabular()
        }
    }

    private func alfredHeroCard(current: (book: IOSAlfredBook, unit: IOSAlfredUnit, lesson: IOSAlfredLesson)?, totalCount: Int) -> some View {
        let doneCount = progress.completedLessons.count
        let frac = totalCount > 0 ? min(1.0, Double(doneCount) / Double(totalCount)) : 0
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("GIÁO TRÌNH ALFRED")
                    .font(PracticeQuietTokens.font(size: 12.5, weight: .bold))
                    .foregroundStyle(PracticeQuietTokens.gold)
                Spacer()
                Image(systemName: "pianokeys")
                    .font(.title3)
                    .foregroundStyle(PracticeQuietTokens.gold.opacity(0.85))
            }
            if let cur = current {
                Text("Cấp độ \(cur.book.bookNumber)  /  Chương \(cur.unit.unitNumber)  /  \(cur.lesson.pageLabel)")
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .foregroundStyle(PracticeQuietTokens.silverOnNavy)
                Text("\(cur.lesson.lessonTag) · \(cur.lesson.titleVi)")
                    .font(PracticeQuietTokens.font(size: 21, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            HStack(spacing: 12) {
                Button(action: onOpenReader) {
                    Label("Mở bài học", systemImage: "arrow.up.right")
                        .font(PracticeQuietTokens.font(size: 14, weight: .semibold))
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(PracticeQuietTokens.gold)
                        .foregroundStyle(PracticeQuietTokens.darkInkOnGold)
                        .clipShape(Capsule(style: .continuous))
                }.buttonStyle(.plain)

                Button(action: onOpenToc) {
                    Label("Mục lục", systemImage: "list.bullet")
                        .font(PracticeQuietTokens.font(size: 14, weight: .medium))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(PracticeQuietTokens.glassOnNavy)
                        .foregroundStyle(Color.white)
                        .clipShape(Capsule(style: .continuous))
                        .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.glassBorder, lineWidth: 1))
                }.buttonStyle(.plain)
            }
            HStack(spacing: 10) {
                Text("\(doneCount)/\(max(1, totalCount)) bài")
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .foregroundStyle(PracticeQuietTokens.silverOnNavy)
                    .appllamaTabular()
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.20)).frame(height: 6)
                        Capsule().fill(PracticeQuietTokens.gold).frame(width: max(6, g.size.width * frac), height: 6)
                    }
                }.frame(height: 6)
            }.padding(.top, 2)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [PracticeQuietTokens.navy, PracticeQuietTokens.navyHeroEnd], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture { onOpenReader() }
    }
}
