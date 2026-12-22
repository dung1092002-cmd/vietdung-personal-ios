import SwiftUI

enum VirtualKeyboardSpan: Int, CaseIterable, Identifiable {
    case full88Keys = 0
    case fourOctaves = 1
    case twoOctaves = 2

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .full88Keys: return "Đủ 88 Phím (A0–C8)"
        case .fourOctaves: return "4 Quãng (C2–B5)"
        case .twoOctaves: return "2 Quãng (C4–B5)"
        }
    }
}

struct InteractiveGrandKeyboardView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var span: VirtualKeyboardSpan = .full88Keys
    @State private var baseOctaveMidi: UInt8 = 36

    private var rangeBounds: ClosedRange<UInt8> {
        switch span {
        case .full88Keys:
            return 21...108
        case .fourOctaves:
            let start = min(60, max(24, baseOctaveMidi))
            return start...min(108, start + 47)
        case .twoOctaves:
            let start = min(84, max(24, baseOctaveMidi))
            return start...min(108, start + 23)
        }
    }

    private func headlineText(heldSorted: [UInt8], guidedTargets: Set<UInt8>) -> String {
        if !heldSorted.isEmpty {
            return "Đang nhấn: " + heldSorted.map(PitchHelper.bilingual).joined(separator: " + ")
        }
        if piano.guidedWaitMode && !guidedTargets.isEmpty {
            return "Cần bấm: " + guidedTargets.sorted().map(PitchHelper.bilingual).joined(separator: " + ")
        }
        return "Đàn 88 phím Yamaha P-45B (A0–C8) đồng bộ 1:1 thời gian thực"
    }

    var body: some View {
        let bounds = rangeBounds
        let guidedTargets = piano.currentGuidedTargetNotes
        let heldSorted = piano.activeHeldNotes.keys.sorted()
        let keyHeight: CGFloat = sizeClass == .regular ? 178 : 136

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(headlineText(heldSorted: heldSorted, guidedTargets: guidedTargets))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(heldSorted.isEmpty ? Color.secondary : AppllamaTokens.Semantic.positive)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(piano.sustainPedalDown ? "Pedal: Vang" : "Pedal: Nhả")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(piano.sustainPedalDown ? AppllamaTokens.Semantic.positive : Color.secondary)
                    .appllamaTabular()
                Picker("Khung đàn", selection: $span) {
                    ForEach(VirtualKeyboardSpan.allCases) { s in Text(s.label).tag(s) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: sizeClass == .regular ? 360 : 240)
            }
            .padding(.horizontal, 10)

            GeometryReader { geo in
                let totalWidth = max(100, geo.size.width)
                fullWidthPianoBed(bounds: bounds, totalWidth: totalWidth, whiteH: keyHeight, targets: guidedTargets)
                    .frame(width: totalWidth, height: keyHeight, alignment: .topLeading)
            }
            .frame(height: keyHeight)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(AppllamaTokens.Semantic.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppllamaTokens.Semantic.hairline, lineWidth: AppllamaTokens.hairlineWidth)
        )
        .onChange(of: piano.lastPressedNote) { note in
            guard span != .full88Keys, let n = note else { return }
            let cur = rangeBounds
            if n < cur.lowerBound || n > cur.upperBound {
                let octStart = UInt8(max(24, Int(n / 12) * 12))
                baseOctaveMidi = span == .twoOctaves ? min(84, octStart) : min(60, max(24, octStart > 12 ? octStart - 12 : octStart))
            }
        }
    }

    private func fullWidthPianoBed(bounds: ClosedRange<UInt8>, totalWidth: CGFloat, whiteH: CGFloat, targets: Set<UInt8>) -> some View {
        let whiteNotes = bounds.filter { !PitchHelper.isBlackKey($0) }
        let whiteCount = max(1, whiteNotes.count)
        let whiteW = max(4, (totalWidth - CGFloat(whiteCount - 1)) / CGFloat(whiteCount))
        let pitchStride = whiteW + 1.0
        let whiteIndex = Dictionary(uniqueKeysWithValues: whiteNotes.enumerated().map { ($0.element, $0.offset) })
        let blackNotes = bounds.filter { PitchHelper.isBlackKey($0) }
        let blackW = max(7.5, whiteW * 0.66)
        let blackH = whiteH * 0.60

        return ZStack(alignment: .topLeading) {
            HStack(spacing: 1) {
                ForEach(whiteNotes, id: \.self) { note in
                    let pressed = piano.activeHeldNotes[note] != nil
                    let targeted = targets.contains(note)
                    let isAnchor = Int(note) % 12 == 0 || note == 21
                    TouchPianoKeyCell(
                        note: note, isBlack: false, isPressed: pressed, isTarget: targeted,
                        showLabel: isAnchor || pressed || targeted || whiteW >= 34,
                        isMiddleC: note == 60,
                        onDown: { piano.virtualNoteDown(note: note) },
                        onUp: { piano.virtualNoteUp(note: note) }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: totalWidth, height: whiteH, alignment: .topLeading)
            .zIndex(1)

            ForEach(blackNotes, id: \.self) { note in
                if let leftIdx = whiteIndex[note - 1] {
                    let pressed = piano.activeHeldNotes[note] != nil
                    let targeted = targets.contains(note)
                    let centerX = CGFloat(leftIdx + 1) * pitchStride - 0.5
                    TouchPianoKeyCell(
                        note: note, isBlack: true, isPressed: pressed, isTarget: targeted,
                        showLabel: pressed || targeted || blackW >= 22,
                        isMiddleC: false,
                        onDown: { piano.virtualNoteDown(note: note) },
                        onUp: { piano.virtualNoteUp(note: note) }
                    )
                    .frame(width: blackW, height: blackH)
                    .offset(x: centerX - (blackW * 0.5), y: 0)
                    .zIndex(2)
                }
            }
        }
        .frame(width: totalWidth, height: whiteH, alignment: .topLeading)
    }
}

private struct TouchPianoKeyCell: View {
    let note: UInt8
    let isBlack: Bool
    let isPressed: Bool
    let isTarget: Bool
    let showLabel: Bool
    let isMiddleC: Bool
    let onDown: () -> Void
    let onUp: () -> Void

    @State private var fingerActive: Bool = false

    private var keyFill: Color {
        if isPressed {
            return isTarget ? AppllamaTokens.Semantic.positive : AppllamaTokens.Primitive.goldBrand
        }
        if isTarget {
            return isBlack ? AppllamaTokens.Primitive.navyBrand : AppllamaTokens.Primitive.goldBrand.opacity(0.42)
        }
        return isBlack ? AppllamaTokens.Primitive.obsidian950 : Color.white
    }

    private var keyText: Color {
        if isPressed { return AppllamaTokens.Primitive.obsidian950 }
        return isBlack ? Color.white : AppllamaTokens.Primitive.obsidian950
    }

    var body: some View {
        let radius: CGFloat = isBlack ? 3.5 : 5.0
        let yOffset: CGFloat = isPressed ? (isBlack ? 2.5 : 4.0) : 0
        VStack(spacing: 1) {
            Spacer()
            if isMiddleC && !isPressed {
                Circle()
                    .fill(AppllamaTokens.Primitive.navyBrand)
                    .frame(width: 5, height: 5)
            }
            if showLabel {
                Text(PitchHelper.latin(note))
                    .font(.system(size: isBlack ? 7 : 9, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .appllamaTabular()
                if !isBlack && Int(note) % 12 == 0 {
                    Text(PitchHelper.solfege(note))
                        .font(.system(size: 7.5, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .opacity(0.75)
                }
            }
        }
        .padding(.bottom, isBlack ? 4 : 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(keyFill)
        .foregroundStyle(keyText)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(isTarget ? AppllamaTokens.Primitive.goldBrand : Color.black.opacity(isBlack ? 0.45 : 0.16),
                        lineWidth: isTarget ? 1.5 : 0.6)
        )
        .offset(y: yOffset)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !fingerActive { fingerActive = true; onDown() } }
            .onEnded { _ in if fingerActive { fingerActive = false; onUp() } })
        .onDisappear { if fingerActive { fingerActive = false; onUp() } }
    }
}
