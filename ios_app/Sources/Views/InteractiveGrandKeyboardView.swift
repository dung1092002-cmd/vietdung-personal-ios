import SwiftUI

enum VirtualKeyboardSpan: Int, CaseIterable, Identifiable {
    case twoOctaves = 0
    case fourOctaves = 1
    case full88Keys = 2

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .twoOctaves: return "2 Quãng"
        case .fourOctaves: return "4 Quãng (2 tay)"
        case .full88Keys: return "88 Phím P-45B"
        }
    }
}

struct InteractiveGrandKeyboardView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var span: VirtualKeyboardSpan = .fourOctaves
    @State private var baseOctaveMidi: UInt8 = 36
    @State private var autoFollow: Bool = true
    @State private var didInitSpan: Bool = false

    private var rangeBounds: ClosedRange<UInt8> {
        switch span {
        case .twoOctaves:
            let start = min(84, max(24, baseOctaveMidi))
            return start...min(108, start + 23)
        case .fourOctaves:
            let start = min(60, max(24, baseOctaveMidi))
            return start...min(108, start + 47)
        case .full88Keys:
            return 21...108
        }
    }

    private func headlineText(heldSorted: [UInt8], guidedTargets: Set<UInt8>) -> String {
        if !heldSorted.isEmpty {
            return "Đang nhấn: " + heldSorted.map(PitchHelper.bilingual).joined(separator: " + ")
        }
        if piano.guidedWaitMode && !guidedTargets.isEmpty {
            return "Cần bấm: " + guidedTargets.sorted().map(PitchHelper.bilingual).joined(separator: " + ")
        }
        return "Đàn giả lập đồng bộ 1:1 — bấm phím trên P-45B hoặc chạm trực tiếp"
    }

    var body: some View {
        let bounds = rangeBounds
        let guidedTargets = piano.currentGuidedTargetNotes
        let heldSorted = piano.activeHeldNotes.keys.sorted()

        VStack(alignment: .leading, spacing: AppllamaTokens.Space.s8) {
            HStack(spacing: AppllamaTokens.Space.s8) {
                Picker("Khung đàn", selection: $span) {
                    ForEach(VirtualKeyboardSpan.allCases) { s in Text(s.label).tag(s) }
                }
                .pickerStyle(.segmented)
                .onChange(of: span) { next in
                    if next == .twoOctaves { baseOctaveMidi = 60 }
                    else if next == .fourOctaves { baseOctaveMidi = 36 }
                }
                if span != .full88Keys {
                    Toggle("Tự trượt", isOn: $autoFollow).font(.caption.weight(.semibold)).fixedSize()
                }
            }

            mini88KeyRadar(bounds: bounds, targets: guidedTargets)

            HStack {
                Text(headlineText(heldSorted: heldSorted, guidedTargets: guidedTargets))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(heldSorted.isEmpty ? Color.secondary : AppllamaTokens.Semantic.positive)
                    .lineLimit(1)
                Spacer()
                Text(piano.sustainPedalDown ? "Pedal: Vang" : "Pedal: Nhả")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(piano.sustainPedalDown ? AppllamaTokens.Semantic.positive : Color.secondary)
                    .appllamaTabular()
            }

            GeometryReader { geo in
                let whiteNotes = bounds.filter { !PitchHelper.isBlackKey($0) }
                let minWhiteW: CGFloat = sizeClass == .regular ? (span == .full88Keys ? 24 : 30) : 38
                let fittedW = max(minWhiteW, (geo.size.width - 4) / CGFloat(max(1, whiteNotes.count)))
                let totalW = fittedW * CGFloat(whiteNotes.count)
                let whiteH: CGFloat = sizeClass == .regular ? 146 : 124

                ScrollView(.horizontal, showsIndicators: totalW > geo.size.width + 4) {
                    layeredPianoBed(bounds: bounds, whiteNotes: whiteNotes, whiteW: fittedW, whiteH: whiteH, targets: guidedTargets)
                        .frame(width: totalW, height: whiteH)
                }
            }
            .frame(height: sizeClass == .regular ? 152 : 130)
        }
        .appllamaCard(padding: AppllamaTokens.Space.s12)
        .onAppear {
            if !didInitSpan {
                didInitSpan = true
                span = sizeClass == .regular ? .fourOctaves : .twoOctaves
                baseOctaveMidi = sizeClass == .regular ? 36 : 60
            }
        }
        .onChange(of: piano.lastPressedNote) { note in
            guard autoFollow, span != .full88Keys, let n = note else { return }
            let cur = rangeBounds
            if n < cur.lowerBound || n > cur.upperBound {
                let octStart = UInt8(max(24, Int(n / 12) * 12))
                let nextBase: UInt8 = span == .twoOctaves ? min(84, octStart) : min(60, max(24, octStart > 12 ? octStart - 12 : octStart))
                withAnimation(.easeOut(duration: 0.16)) { baseOctaveMidi = nextBase }
            }
        }
    }

    private func radarColor(note: UInt8, bounds: ClosedRange<UInt8>, targets: Set<UInt8>) -> Color {
        if piano.activeHeldNotes[note] != nil || piano.activeHeldNotes[note + 1] != nil {
            return AppllamaTokens.Semantic.positive
        }
        if targets.contains(note) || targets.contains(note + 1) {
            return AppllamaTokens.Primitive.goldBrand
        }
        return bounds.contains(note) ? AppllamaTokens.Semantic.surfaceElevated : AppllamaTokens.Semantic.surfaceSubtle
    }

    private func mini88KeyRadar(bounds: ClosedRange<UInt8>, targets: Set<UInt8>) -> some View {
        let allWhites = (UInt8(21)...UInt8(108)).filter { !PitchHelper.isBlackKey($0) }
        return GeometryReader { geo in
            let w = geo.size.width / CGFloat(allWhites.count)
            Canvas { ctx, size in
                for (i, note) in allWhites.enumerated() {
                    let rect = CGRect(x: CGFloat(i) * w, y: 0, width: max(1, w - 0.6), height: size.height)
                    ctx.fill(Path(rect), with: .color(radarColor(note: note, bounds: bounds, targets: targets)))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(AppllamaTokens.Semantic.hairline))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { val in
                guard span != .full88Keys else { return }
                let ratio = min(1, max(0, val.location.x / max(1, geo.size.width)))
                let snapped = UInt8(max(24, (Int(21 + ratio * 87) / 12) * 12))
                baseOctaveMidi = span == .twoOctaves ? min(84, snapped) : min(60, snapped)
            })
        }
        .frame(height: 20)
    }

    private func layeredPianoBed(bounds: ClosedRange<UInt8>, whiteNotes: [UInt8], whiteW: CGFloat, whiteH: CGFloat, targets: Set<UInt8>) -> some View {
        let whiteIndex = Dictionary(uniqueKeysWithValues: whiteNotes.enumerated().map { ($0.element, $0.offset) })
        let blackNotes = bounds.filter { PitchHelper.isBlackKey($0) }
        let blackW = whiteW * 0.62; let blackH = whiteH * 0.60

        return ZStack(alignment: .topLeading) {
            ForEach(whiteNotes, id: \.self) { note in
                TouchPianoKeyCell(
                    note: note, isBlack: false, isPressed: piano.activeHeldNotes[note] != nil,
                    isTarget: targets.contains(note), showLabel: Int(note) % 12 == 0 || whiteW >= 36,
                    onDown: { piano.virtualNoteDown(note: note) }, onUp: { piano.virtualNoteUp(note: note) }
                )
                .frame(width: whiteW - 1.5, height: whiteH)
                .offset(x: CGFloat(whiteIndex[note] ?? 0) * whiteW)
                .zIndex(1)
            }
            ForEach(blackNotes, id: \.self) { note in
                if let leftIdx = whiteIndex[note - 1] {
                    TouchPianoKeyCell(
                        note: note, isBlack: true, isPressed: piano.activeHeldNotes[note] != nil,
                        isTarget: targets.contains(note), showLabel: blackW >= 24,
                        onDown: { piano.virtualNoteDown(note: note) }, onUp: { piano.virtualNoteUp(note: note) }
                    )
                    .frame(width: blackW, height: blackH)
                    .offset(x: CGFloat(leftIdx + 1) * whiteW - (blackW * 0.5))
                    .zIndex(2)
                }
            }
        }
    }
}

private struct TouchPianoKeyCell: View {
    let note: UInt8
    let isBlack: Bool
    let isPressed: Bool
    let isTarget: Bool
    let showLabel: Bool
    let onDown: () -> Void
    let onUp: () -> Void

    @State private var fingerActive: Bool = false

    private var keyFill: Color {
        if isPressed {
            return isTarget ? AppllamaTokens.Semantic.positive : AppllamaTokens.Primitive.goldBrand
        }
        if isTarget {
            return isBlack ? AppllamaTokens.Primitive.navyBrand : AppllamaTokens.Primitive.goldBrand.opacity(0.38)
        }
        return isBlack ? AppllamaTokens.Primitive.obsidian950 : Color.white
    }

    private var keyText: Color {
        if isPressed { return AppllamaTokens.Primitive.obsidian950 }
        return isBlack ? Color.white : AppllamaTokens.Primitive.obsidian950
    }

    var body: some View {
        let radius: CGFloat = isBlack ? 5 : 7
        let yOffset: CGFloat = isPressed ? (isBlack ? 2.5 : 4.0) : 0
        VStack(spacing: 1) {
            Spacer()
            if showLabel {
                Text(PitchHelper.latin(note)).font(.system(size: isBlack ? 8 : 10, weight: .bold)).appllamaTabular()
                if !isBlack && Int(note) % 12 == 0 {
                    Text(PitchHelper.solfege(note)).font(.system(size: 8, weight: .medium)).opacity(0.75)
                }
            }
        }
        .padding(.bottom, isBlack ? 5 : 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(keyFill)
        .foregroundStyle(keyText)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .stroke(isTarget ? AppllamaTokens.Primitive.goldBrand : AppllamaTokens.Semantic.hairline, lineWidth: isTarget ? 1.6 : 1.0))
        .offset(y: yOffset)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !fingerActive { fingerActive = true; onDown() } }
            .onEnded { _ in if fingerActive { fingerActive = false; onUp() } })
        .onDisappear { if fingerActive { fingerActive = false; onUp() } }
    }
}
