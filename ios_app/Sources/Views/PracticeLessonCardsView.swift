import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct PracticePlateZoomTarget: Identifiable {
    let id = UUID()
    let plateKey: String
    let title: String
    let caption: String
}

struct PracticeLessonCardsView: View {
    let lesson: IOSAlfredLesson
    let isDesktopTwoCol: Bool
    @ObservedObject var piano: PianoPracticeEngine
    @Binding var zoomTarget: PracticePlateZoomTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            goalBanner
            if lesson.hasPairedBlockPlates {
                pairedTheoryCards
            } else if lesson.isKeyboardMapLesson {
                keyboardMapCards
            } else {
                standardTheoryCard
            }
        }
    }

    private var goalBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let sub = lesson.subtitleEn, !sub.isEmpty {
                Text(sub)
                    .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
            }
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(PracticeQuietTokens.goldBronze)
                    .frame(width: 24, height: 24)
                    .background(PracticeQuietTokens.goldBadge)
                    .clipShape(Circle())
                (Text("Mục tiêu").font(PracticeQuietTokens.font(size: 15, weight: .semibold)).foregroundColor(PracticeQuietTokens.goldSoftInk)
                 + Text("  ·  \(lesson.goalVi)").font(PracticeQuietTokens.font(size: 15)).foregroundColor(PracticeQuietTokens.bodyInk))
                    .lineSpacing(4)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PracticeQuietTokens.goldSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(PracticeQuietTokens.rememberBorder, lineWidth: 1))
        }
    }

    private var pairedTheoryCards: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(Array(lesson.theoryBlocks.enumerated()), id: \.offset) { idx, b in
                VStack(alignment: .leading, spacing: 0) {
                    if isDesktopTwoCol, let pk = b.illustrationPlate, !pk.isEmpty {
                        HStack(alignment: .center, spacing: 28) {
                            VStack(alignment: .leading, spacing: 12) {
                                blockHeading(b.headingVi)
                                blockBody(b.bodyVi)
                                if let r = b.rememberVi, !r.isEmpty { Self.rememberCallout(r) }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            borderlessPlate(plateKey: pk, title: b.headingVi, caption: b.illustrationCaptionVi ?? b.headingVi)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            blockHeading(b.headingVi)
                            blockBody(b.bodyVi)
                            if let pk = b.illustrationPlate, !pk.isEmpty {
                                borderlessPlate(plateKey: pk, title: b.headingVi, caption: b.illustrationCaptionVi ?? b.headingVi)
                            }
                            if let r = b.rememberVi, !r.isEmpty { Self.rememberCallout(r) }
                        }
                    }
                }
                .padding(isDesktopTwoCol ? 24 : 18)
                .background(PracticeQuietTokens.cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                .id(idx == 1 ? "sec_illustration" : "card_\(idx)")
            }
        }
    }

    private var keyboardMapCards: some View {
        let b0 = lesson.theoryBlocks[0]
        let b1 = lesson.theoryBlocks[1]
        let cap = lesson.diagrams?.first?.captionVi ?? ""
        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                blockHeading(b0.headingVi)
                blockBody(b0.bodyVi)
                PracticeBlackGroupsDiagramView(piano: piano)
                if !cap.isEmpty {
                    Text(cap)
                        .font(PracticeQuietTokens.font(size: 13.5))
                        .foregroundStyle(PracticeQuietTokens.mutedInk)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(isDesktopTwoCol ? 24 : 18)
            .background(PracticeQuietTokens.cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))

            Group {
                if isDesktopTwoCol, let r = b1.rememberVi, !r.isEmpty {
                    GeometryReader { g in
                        let w = max(320, g.size.width - 26)
                        HStack(alignment: .center, spacing: 26) {
                            VStack(alignment: .leading, spacing: 10) {
                                blockHeading(b1.headingVi)
                                blockBody(b1.bodyVi)
                            }.frame(width: w * 0.58, alignment: .leading)
                            Self.rememberCallout(r).frame(width: w * 0.42)
                        }
                    }.frame(minHeight: 138)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        blockHeading(b1.headingVi)
                        blockBody(b1.bodyVi)
                        if let r = b1.rememberVi, !r.isEmpty { Self.rememberCallout(r) }
                    }
                }
            }
            .padding(isDesktopTwoCol ? 24 : 18)
            .background(PracticeQuietTokens.cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        }
    }

    private var standardTheoryCard: some View {
        let singlePlate = lesson.illustrationPlate ?? ""
        let hasSingle = !singlePlate.isEmpty && singlePlate != "warmup_sequence_3" && singlePlate != "pedal_pair"
        return VStack(alignment: .leading, spacing: 14) {
            if isDesktopTwoCol && hasSingle {
                HStack(alignment: .top, spacing: 24) {
                    theoryBlocksStack.frame(maxWidth: .infinity, alignment: .leading)
                    borderlessPlate(plateKey: singlePlate, title: lesson.titleVi, caption: lesson.illustrationAltVi ?? "")
                        .frame(maxWidth: 420)
                }
            } else {
                theoryBlocksStack
                if singlePlate == "warmup_sequence_3" {
                    steppedPlatesRow([
                        ("warmup_01_fist", "1. Nắm tay (1–2)"),
                        ("warmup_02_spread", "2. Xòe ngón (3–4)"),
                        ("warmup_03_wrist_drop", "3. Thả lỏng cổ tay")
                    ])
                } else if singlePlate == "pedal_pair" {
                    steppedPlatesRow([
                        ("pedal_released", "1. Nhả Pedal vang (⌋)"),
                        ("pedal_pressed", "2. Nhấn Pedal vang (⌊)")
                    ])
                } else if hasSingle {
                    borderlessPlate(plateKey: singlePlate, title: lesson.titleVi, caption: lesson.illustrationAltVi ?? "")
                }
            }
        }
        .padding(isDesktopTwoCol ? 24 : 18)
        .background(PracticeQuietTokens.cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
    }

    private var theoryBlocksStack: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(lesson.theoryBlocks.enumerated()), id: \.offset) { _, b in
                if !b.headingVi.isEmpty { blockHeading(b.headingVi) }
                if !b.bodyVi.isEmpty { blockBody(b.bodyVi) }
                if let r = b.rememberVi, !r.isEmpty { Self.rememberCallout(r) }
            }
        }
    }

    private func steppedPlatesRow(_ items: [(String, String)]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(items, id: \.0) { file, step in
                borderlessPlate(plateKey: file, title: step, caption: step)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    func borderlessPlate(plateKey: String, title: String, caption: String) -> some View {
        VStack(spacing: 8) {
            #if canImport(UIKit)
            if let img = IOSAlfredCatalog.loadPlateImage(plateKey) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 520)
                    .background(Color.white)
                    .onTapGesture {
                        zoomTarget = PracticePlateZoomTarget(plateKey: plateKey, title: title, caption: caption)
                    }
            }
            #endif
            if !caption.isEmpty {
                Text(caption)
                    .font(PracticeQuietTokens.font(size: 13.5))
                    .foregroundStyle(PracticeQuietTokens.mutedInk)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func blockHeading(_ t: String) -> some View {
        Text(t).font(PracticeQuietTokens.font(size: 19, weight: .semibold)).foregroundStyle(PracticeQuietTokens.headingInk)
    }

    private func blockBody(_ t: String) -> some View {
        Text(t).font(PracticeQuietTokens.font(size: 15.5)).foregroundStyle(PracticeQuietTokens.bodyInk).lineSpacing(5)
    }

    static func rememberCallout(_ text: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb").foregroundStyle(PracticeQuietTokens.goldBronze)
                Text("Ghi nhớ").font(PracticeQuietTokens.font(size: 14.5, weight: .semibold)).foregroundStyle(PracticeQuietTokens.goldSoftInk)
            }
            Rectangle().fill(PracticeQuietTokens.rememberBorder).frame(width: 1, height: 22)
            Text(text)
                .font(PracticeQuietTokens.font(size: 14.5))
                .foregroundStyle(PracticeQuietTokens.goldSoftInk)
                .lineSpacing(4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(PracticeQuietTokens.goldSoft)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(PracticeQuietTokens.rememberBorder, lineWidth: 1))
    }
}
