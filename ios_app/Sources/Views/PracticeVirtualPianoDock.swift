import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Smart collapsible 2-octave virtual piano dock (auto-hidden on theory/quiz, collapsible into slim navy horizontal bar).
struct PracticeVirtualPianoDock: View {
    @ObservedObject var piano: PianoPracticeEngine
    @Binding var isCollapsed: Bool
    let isCompact: Bool

    var body: some View {
        if isCollapsed {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { isCollapsed = false }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.bold))
                        .padding(6)
                        .background(PracticeQuietTokens.glassOnNavy)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    Circle().fill(PracticeQuietTokens.gold).frame(width: 7, height: 7)
                    Text("Đàn ảo")
                        .font(PracticeQuietTokens.font(size: 14, weight: .semibold))
                        .foregroundStyle(PracticeQuietTokens.gold)
                    Text("·  \(piano.selectedExercise.title)  ·  25 phím Đô4 – Đô6")
                        .font(PracticeQuietTokens.font(size: 13))
                        .foregroundStyle(PracticeQuietTokens.silverOnNavy)
                        .lineLimit(1)
                    Spacer()
                    Text("Mở đàn ảo ⌃")
                        .font(PracticeQuietTokens.font(size: 13, weight: .semibold))
                        .foregroundStyle(PracticeQuietTokens.gold)
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(PracticeQuietTokens.navy)
                .foregroundStyle(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }.buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Label("Đàn ảo", systemImage: "pianokeys")
                        .font(PracticeQuietTokens.font(size: 16, weight: .semibold))
                        .foregroundStyle(PracticeQuietTokens.headingInk)

                    Menu {
                        ForEach(PianoExerciseSpec.drills) { d in
                            Button(d.title) { piano.selectSong(d) }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(piano.selectedExercise.title).lineLimit(1)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                        .foregroundStyle(PracticeQuietTokens.headingInk)
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .background(PracticeQuietTokens.subtleBg)
                        .clipShape(Capsule(style: .continuous))
                        .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                        .frame(maxWidth: 250, alignment: .leading)
                    }

                    Spacer(minLength: 4)

                    if !piano.armed {
                        Button { piano.armRecording(freePlay: false) } label: {
                            Label("Bắt đầu tập", systemImage: "play.fill")
                                .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                                .padding(.horizontal, 13).padding(.vertical, 7)
                                .background(PracticeQuietTokens.gold)
                                .foregroundStyle(PracticeQuietTokens.darkInkOnGold)
                                .clipShape(Capsule(style: .continuous))
                        }.buttonStyle(.plain)
                    } else {
                        Button { piano.finishTake(interrupted: false) } label: {
                            Text("Chấm nốt")
                                .font(PracticeQuietTokens.font(size: 13.5, weight: .semibold))
                                .padding(.horizontal, 13).padding(.vertical, 7)
                                .background(PracticeQuietTokens.activePillBg)
                                .foregroundStyle(PracticeQuietTokens.activePillInk)
                                .clipShape(Capsule(style: .continuous))
                        }.buttonStyle(.plain)

                        Button { piano.cancelArmed() } label: {
                            Text("Hủy lượt")
                                .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                                .padding(.horizontal, 11).padding(.vertical, 7)
                                .background(PracticeQuietTokens.subtleBg)
                                .foregroundStyle(PracticeQuietTokens.headingInk)
                                .clipShape(Capsule(style: .continuous))
                        }.buttonStyle(.plain)
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { isCollapsed = true }
                    } label: {
                        Label("Ẩn đàn", systemImage: "chevron.down")
                            .font(PracticeQuietTokens.font(size: 13, weight: .medium))
                            .padding(.horizontal, 11).padding(.vertical, 7)
                            .background(PracticeQuietTokens.subtleBg)
                            .foregroundStyle(PracticeQuietTokens.headingInk)
                            .clipShape(Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                    }.buttonStyle(.plain)
                }

                FiveLineStaffCardView(piano: piano)

                if isCompact {
                    ScrollView(.horizontal, showsIndicators: true) {
                        PianoTwoOctaveView(piano: piano, height: 118).frame(width: 660)
                    }
                } else {
                    PianoTwoOctaveView(piano: piano, height: 134)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(PracticeQuietTokens.cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
        }
    }
}

struct AlfredOriginalPagesSheet: View {
    let lesson: IOSAlfredLesson
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let pages = lesson.rawPages ?? []
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ForEach(pages, id: \.self) { pg in
                        #if canImport(UIKit)
                        if let img = IOSAlfredCatalog.loadRawPageImage(pg) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(PracticeQuietTokens.cardBorder, lineWidth: 1))
                        }
                        #endif
                    }
                }.padding(16)
            }
            .background(PracticeQuietTokens.creamBg)
            .navigationTitle("Sách gốc · \(lesson.pageLabel)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } } }
        }
    }
}

struct AlfredPlateZoomSheet: View {
    let target: PracticePlateZoomTarget
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                #if canImport(UIKit)
                if let img = IOSAlfredCatalog.loadPlateImage(target.plateKey) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .padding(16)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                #endif
                if !target.caption.isEmpty {
                    Text(target.caption)
                        .font(PracticeQuietTokens.font(size: 14))
                        .foregroundStyle(PracticeQuietTokens.mutedInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PracticeQuietTokens.creamBg)
            .navigationTitle(target.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } } }
        }
    }
}
