import SwiftUI

struct ImprovDroplet {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var r: CGFloat
    var life: Double
    var maxLife: Double
}

struct ImprovCapsule {
    let note: UInt8
    var bottomY: CGFloat
    var topY: CGFloat
    var alpha: Double
    var growing: Bool
}

/// 88-key 3D Improv Studio with 60fps aqua-blue waterfall jets, droplets, and calm light-beam mode.
struct PianoImprovStageView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    var isFullScreen: Bool = false

    @State private var waterfallOn: Bool = true
    @State private var showFullCover: Bool = false
    @State private var capsules: [ImprovCapsule] = []
    @State private var droplets: [ImprovDroplet] = []
    @State private var lastTick: Date = Date()
    @State private var lastHeld: Set<UInt8> = []
    @State private var demoTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 10) {
            controlCard
            stageCanvasCard
        }
        .fullScreenCover(isPresented: $showFullCover) {
            ZStack(alignment: .topTrailing) {
                AppllamaTokens.Primitive.studioRow2.ignoresSafeArea()
                VStack(spacing: 8) {
                    controlCard.padding(.horizontal, 10).padding(.top, 8)
                    stageBody(minH: 460)
                }
                Button { showFullCover = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white.opacity(0.85))
                }.padding(14).accessibilityLabel("Thoát toàn màn hình")
            }
            .statusBarHidden(true)
        }
        .onDisappear { demoTask?.cancel() }
    }

    private var controlCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(midi.connectedSources.isEmpty ? Color.secondary : AppllamaTokens.Semantic.positive).frame(width: 9, height: 9)
                Text("Yamaha P-45B · USB TO HOST (Phím thật & Pedal CC64)")
                    .font(.caption.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                Spacer()
                Button { midi.refreshSources(); AppllamaHaptics.selection() } label: { Image(systemName: "arrow.clockwise") }
                    .foregroundStyle(.white.opacity(0.8))
                if !isFullScreen {
                    Button { showFullCover = true } label: { Label("Toàn màn", systemImage: "arrow.up.left.and.arrow.down.right").font(.caption2.weight(.semibold)) }
                        .padding(.horizontal, 9).padding(.vertical, 5).background(AppllamaTokens.Primitive.studioPill).foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    modeBtn("Thác nước (Nước bay)", icon: "water.waves", active: waterfallOn) { waterfallOn = true; AppllamaHaptics.selection() }
                    modeBtn("Ngẫu hứng tự do", icon: "sparkles", active: !waterfallOn) { waterfallOn = false; AppllamaHaptics.selection() }
                    modeBtn(piano.armed ? "Dừng & Lưu" : "Ghi âm", icon: piano.armed ? "stop.fill" : "record.circle", active: piano.armed) {
                        if piano.armed { piano.finishTake(interrupted: false) } else { piano.armRecording(freePlay: true) }
                    }
                    modeBtn("Thử bàn phím ảo", icon: "pianokeys", active: false) { playDemoWave() }
                }
            }
        }
        .padding(12)
        .background(AppllamaTokens.Primitive.studioRow1)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
    }

    private func modeBtn(_ title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.caption2.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 6)
        }
        .background(active ? AppllamaTokens.Primitive.studioActive : AppllamaTokens.Primitive.studioPill)
        .foregroundStyle(active ? AppllamaTokens.Primitive.studioIce : .white.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(active ? AppllamaTokens.Primitive.studioAqua : AppllamaTokens.Primitive.studioBorder, lineWidth: active ? 1.4 : 1))
    }

    private var stageCanvasCard: some View {
        stageBody(minH: 380)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
    }

    private func stageBody(minH: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            GeometryReader { geo in
                let w = max(320, geo.size.width)
                let h = max(minH, geo.size.height)
                let keyH: CGFloat = min(162, max(112, h * 0.27))
                let fallH = max(140, h - keyH)

                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        Canvas { ctx, size in
                            let held = piano.activeHeldNotes
                            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                                     with: .linearGradient(Gradient(colors: [AppllamaTokens.Primitive.studioRow2, AppllamaTokens.Primitive.studioRow1]),
                                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                            for (n, vel) in held {
                                let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: n, width: size.width)
                                let intensity = 0.45 + (Double(vel) / 127.0) * 0.55
                                let colH = size.height * (waterfallOn ? 0.80 : 0.55)
                                ctx.fill(Path(CGRect(x: nx - 3, y: size.height - colH, width: nw + 6, height: colH)),
                                         with: .color(AppllamaTokens.Primitive.studioAqua.opacity(intensity * (waterfallOn ? 0.34 : 0.24))))
                                ctx.fill(Path(ellipseIn: CGRect(x: nx - nw * 1.1, y: size.height - 16, width: nw * 3.2, height: 32)),
                                         with: .color(AppllamaTokens.Primitive.studioIce.opacity(intensity * 0.45)))
                            }
                            if waterfallOn {
                                for c in capsules {
                                    let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: c.note, width: size.width)
                                    let hh = max(10, min(c.bottomY, size.height) - max(0, c.topY))
                                    ctx.fill(Path(roundedRect: CGRect(x: nx + 1, y: max(0, c.topY), width: max(4, nw - 2), height: hh), cornerRadius: 4),
                                             with: .color(AppllamaTokens.Primitive.studioIce.opacity(c.alpha * 0.85)))
                                }
                                for d in droplets {
                                    let op = max(0, 1.0 - d.life / d.maxLife)
                                    ctx.fill(Path(ellipseIn: CGRect(x: d.x - d.r, y: d.y - d.r, width: d.r * 2, height: d.r * 2.4)),
                                             with: .color(AppllamaTokens.Primitive.studioIce.opacity(op * 0.88)))
                                }
                            }
                        }
                        Text(waterfallOn ? "Chế độ: Ngẫu hứng • Thác nước & nước bay: Bật" : "Chế độ: Ngẫu hứng tự do (Ánh sáng dịu)")
                            .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.88))
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(AppllamaTokens.Primitive.studioRow1.opacity(0.82))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .padding(.top, 10)
                    }
                    .frame(width: w, height: fallH)

                    WaterfallSynthesiaKeyboardBed(piano: piano, bars: [], playheadSec: 0, showLabels: false, width: w, height: keyH)
                        .frame(width: w, height: keyH)
                }
                .onChange(of: timeline.date) { now in stepEffects(now: now, w: w, fallH: fallH) }
            }
        }
        .frame(minHeight: minH)
    }

    private func stepEffects(now: Date, w: CGFloat, fallH: CGFloat) {
        let dt = min(0.05, max(0.001, now.timeIntervalSince(lastTick)))
        lastTick = now
        let heldSet = Set(piano.activeHeldNotes.keys)
        for n in heldSet.subtracting(lastHeld) {
            let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: n, width: w)
            if waterfallOn {
                capsules.append(ImprovCapsule(note: n, bottomY: fallH, topY: fallH - 12, alpha: 1.0, growing: true))
                for _ in 0..<8 where droplets.count < 220 {
                    droplets.append(ImprovDroplet(x: nx + nw * 0.5 + CGFloat.random(in: -10...10), y: fallH - 6,
                                                  vx: CGFloat.random(in: -85...85), vy: CGFloat.random(in: -260 ... -110),
                                                  r: CGFloat.random(in: 1.5...3.2), life: 0, maxLife: Double.random(in: 0.45...0.85)))
                }
            }
        }
        for n in lastHeld.subtracting(heldSet) {
            for i in capsules.indices where capsules[i].note == n && capsules[i].growing { capsules[i].growing = false }
        }
        lastHeld = heldSet
        let rise: CGFloat = 220 * CGFloat(dt)
        capsules = capsules.compactMap { c in
            var nc = c; nc.topY -= rise; if !nc.growing { nc.bottomY -= rise }
            if nc.topY < fallH * 0.35 { nc.alpha -= dt * 1.4 }
            return (nc.bottomY < -20 || nc.alpha <= 0.02) ? nil : nc
        }
        droplets = droplets.compactMap { d in
            var nd = d; nd.life += dt; if nd.life >= nd.maxLife { return nil }
            nd.vy += 320 * CGFloat(dt); nd.x += nd.vx * CGFloat(dt); nd.y += nd.vy * CGFloat(dt)
            return nd.y > fallH + 4 ? nil : nd
        }
    }

    private func playDemoWave() {
        demoTask?.cancel()
        let chord: [UInt8] = [48, 55, 60, 64, 67, 71, 74]
        demoTask = Task { @MainActor in
            for n in chord {
                if Task.isCancelled { break }
                piano.virtualNoteDown(note: n, velocity: 94)
                try? await Task.sleep(nanoseconds: 120_000_000)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    piano.virtualNoteUp(note: n)
                }
            }
        }
    }
}
