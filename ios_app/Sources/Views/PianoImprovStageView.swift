import SwiftUI

/// 88-key 3D Improv & Song-Sync Waterfall Studio: silky water ribbons, compact splash crowns,
/// luminous rising note pills, live Pedal badge, and true edge-to-edge fullscreen (Landscape on iPhone).
struct PianoImprovStageView: View {
    @ObservedObject var piano: PianoPracticeEngine
    @ObservedObject var midi: CoreMIDIService
    @ObservedObject private var player = ExpressiveScorePlayer.shared
    var isFullScreen: Bool = false

    @State private var waterfallOn: Bool = true
    @State private var showCapsules: Bool = true
    @State private var showFullCover: Bool = false
    @State private var showFsChrome: Bool = false
    @State private var selectedEntryId: String = IOSPianoScoreRegistry.entries.first?.id ?? ""
    @State private var capsules: [ImprovCapsule] = []
    @State private var droplets: [ImprovDroplet] = []
    @State private var splashes: [ImprovSplash] = []
    @State private var lastTick: Date = Date()
    @State private var lastHeld: Set<UInt8> = []
    @State private var demoTask: Task<Void, Never>?

    private var selectedEntry: IOSPianoLibraryEntry? {
        IOSPianoScoreRegistry.entries.first { $0.id == selectedEntryId } ?? IOSPianoScoreRegistry.entries.first
    }

    var body: some View {
        VStack(spacing: 10) {
            controlCard
            stageBody(minH: 400, edgeToEdge: false)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
        }
        .fullScreenCover(isPresented: $showFullCover) {
            ZStack(alignment: .topTrailing) {
                AppllamaTokens.Primitive.studioRow2.ignoresSafeArea(.all)
                stageBody(minH: 300, edgeToEdge: true)
                    .ignoresSafeArea(.all)
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.18)) { showFsChrome.toggle() } }
                if showFsChrome {
                    HStack(spacing: 8) {
                        Button { toggleSelectedSong() } label: {
                            Label(player.isPlaying ? "Dừng" : "Phát", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.caption2.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 6)
                        }.background(AppllamaTokens.Primitive.studioRow1.opacity(0.88)).foregroundStyle(.white).clipShape(Capsule())
                        Button { showCapsules.toggle() } label: {
                            Text(showCapsules ? "Viên nốt: Bật" : "Viên nốt: Tắt").font(.caption2.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 6)
                        }.background(AppllamaTokens.Primitive.studioRow1.opacity(0.88)).foregroundStyle(AppllamaTokens.Primitive.studioIce).clipShape(Capsule())
                        Button { showFullCover = false } label: {
                            Label("Thoát", systemImage: "xmark").font(.caption2.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 6)
                        }.background(AppllamaTokens.Primitive.studioRow1.opacity(0.92)).foregroundStyle(.white).clipShape(Capsule())
                    }.padding(.top, 12).padding(.trailing, 14)
                }
            }
            .ignoresSafeArea(.all).statusBarHidden(true).persistentSystemOverlays(.hidden)
            .onAppear {
                showFsChrome = false
                if IOSOrientationHelper.isPhone { IOSOrientationHelper.requestLandscape() }
            }
            .onDisappear { if IOSOrientationHelper.isPhone { IOSOrientationHelper.requestAll() } }
        }
        .onDisappear { demoTask?.cancel() }
    }

    private var controlCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    Menu {
                        ForEach(IOSPianoScoreRegistry.entries) { e in
                            Button(e.displayVietnameseTitle) {
                                selectedEntryId = e.id
                                if player.isPlaying { player.play(e.fullScore, engine: piano) }
                            }
                        }
                    } label: {
                        Label(selectedEntry?.displayVietnameseTitle ?? "Chọn bài", systemImage: "music.note.list")
                            .font(.caption.weight(.semibold)).lineLimit(1)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(AppllamaTokens.Primitive.studioPill).foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    Button { toggleSelectedSong() } label: { Label(player.isPlaying ? "Dừng" : "Phát", systemImage: player.isPlaying ? "pause.fill" : "play.fill").font(.caption.weight(.bold)).padding(.horizontal, 11).padding(.vertical, 6) }.background(AppllamaTokens.Primitive.goldBrand).foregroundStyle(AppllamaTokens.Primitive.obsidian950).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    modeBtn(player.usePedal ? "Pedal: Bật" : "Pedal: Tắt", icon: "waveform", active: player.usePedal) { player.usePedal.toggle() }
                    modeBtn(player.muteAudio ? "Âm mẫu: TẮT" : "Âm mẫu: Bật", icon: player.muteAudio ? "speaker.slash" : "speaker.wave.2", active: !player.muteAudio) { player.muteAudio.toggle(); if player.muteAudio { piano.synth.panicAllNotesOff() } }
                    if !isFullScreen { modeBtn("Toàn màn", icon: "arrow.up.left.and.arrow.down.right", active: false) { showFullCover = true } }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    modeBtn("Thác nước", icon: "water.waves", active: waterfallOn) { waterfallOn = true; AppllamaHaptics.selection() }
                    modeBtn("Viên nốt: \(showCapsules ? "Bật" : "Tắt")", icon: "capsule", active: showCapsules) { showCapsules.toggle() }
                    modeBtn("Ánh sáng dịu", icon: "sparkles", active: !waterfallOn) { waterfallOn = false; AppllamaHaptics.selection() }
                    modeBtn(piano.armed ? "Dừng & Lưu" : "Ghi âm", icon: piano.armed ? "stop.fill" : "record.circle", active: piano.armed) { if piano.armed { piano.finishTake(interrupted: false) } else { piano.armRecording(freePlay: true) } }
                    modeBtn("Thử hợp âm", icon: "pianokeys", active: false) { playDemoWave() }
                }
            }
        }
        .padding(10).background(AppllamaTokens.Primitive.studioRow1)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
    }

    private func modeBtn(_ title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: icon).font(.caption2.weight(.semibold)).padding(.horizontal, 9).padding(.vertical, 6) }
            .background(active ? AppllamaTokens.Primitive.studioActive : AppllamaTokens.Primitive.studioPill)
            .foregroundStyle(active ? AppllamaTokens.Primitive.studioIce : .white.opacity(0.84))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(active ? AppllamaTokens.Primitive.studioAqua : AppllamaTokens.Primitive.studioBorder, lineWidth: active ? 1.3 : 1))
    }

    private func toggleSelectedSong() { if let e = selectedEntry { player.togglePlay(e.fullScore, engine: piano) } }

    private func stageBody(minH: CGFloat, edgeToEdge: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            GeometryReader { geo in
                let w = max(320, geo.size.width); let h = max(minH, geo.size.height)
                let keyH: CGFloat = min(182, max(88, h * 0.23))
                let fallH = max(120, h - keyH)
                let tSec = timeline.date.timeIntervalSinceReferenceDate

                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        Canvas { ctx, size in
                            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [AppllamaTokens.Primitive.studioRow2, AppllamaTokens.Primitive.studioRow1]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                            let held = piano.activeHeldNotes
                            #if canImport(UIKit)
                            let pIce = IOSWaterSprites.image("plume_0.png").map { ctx.resolve(Image(uiImage: $0)) }
                            let pSap = IOSWaterSprites.image("plume_lh.png").map { ctx.resolve(Image(uiImage: $0)) }
                            let flare = IOSWaterSprites.image("flare_real.png").map { ctx.resolve(Image(uiImage: $0)) }
                            let bub = IOSWaterSprites.image("bubble_real.png").map { ctx.resolve(Image(uiImage: $0)) }
                            let mist = IOSWaterSprites.image("mist_real.png").map { ctx.resolve(Image(uiImage: $0)) }
                            let spImgs = (0...3).compactMap { IOSWaterSprites.image("splash_f\($0).png").map { ctx.resolve(Image(uiImage: $0)) } }
                            #endif
                            for (n, vel) in held {
                                let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: n, width: size.width)
                                let cx = nx + nw * 0.5; let vn = Double(vel) / 127.0
                                let colH = size.height * (waterfallOn ? CGFloat(0.72 + 0.20 * vn) : 0.50)
                                let colW = max(18, nw * (waterfallOn ? 1.65 : 1.25))
                                #if canImport(UIKit)
                                if waterfallOn, let pl = (n >= 60 ? pIce : pSap) {
                                    let tileH = max(220, colW * 4.4); let off = CGFloat((tSec * 220 + Double(n) * 53).truncatingRemainder(dividingBy: Double(tileH)))
                                    var y = size.height + off - tileH
                                    ctx.drawLayer { layer in
                                        layer.opacity = 0.78
                                        layer.clip(to: Path(CGRect(x: cx - colW * 0.5, y: size.height - colH, width: colW, height: colH)))
                                        while y > size.height - colH - tileH { layer.draw(pl, in: CGRect(x: cx - colW * 0.5, y: y, width: colW, height: tileH + 1)); y -= tileH }
                                    }
                                    if let fl = flare { ctx.draw(fl, in: CGRect(x: cx - 44, y: size.height - 22, width: 88, height: 34)) }
                                    if let ms = mist { ctx.opacity = 0.24; ctx.draw(ms, in: CGRect(x: cx - 48, y: size.height - 40, width: 96, height: 52)); ctx.opacity = 1.0 }
                                } else {
                                    ctx.fill(Path(CGRect(x: cx - colW * 0.5, y: size.height - colH, width: colW, height: colH)), with: .color(AppllamaTokens.Primitive.studioAqua.opacity(0.28)))
                                }
                                #else
                                ctx.fill(Path(CGRect(x: cx - colW * 0.5, y: size.height - colH, width: colW, height: colH)), with: .color(AppllamaTokens.Primitive.studioAqua.opacity(0.32)))
                                #endif
                            }
                            if waterfallOn && showCapsules {
                                for c in capsules {
                                    let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: c.note, width: size.width)
                                    let pw = max(7, nw * 0.76); let cx = nx + nw * 0.5
                                    let hh = max(14, min(c.bottomY, size.height - 22) - max(0, c.topY))
                                    let col = c.isRightHand ? AppllamaTokens.Primitive.studioIce : AppllamaTokens.Primitive.studioAqua
                                    ctx.fill(Path(roundedRect: CGRect(x: cx - pw * 0.5, y: max(0, c.topY), width: pw, height: hh), cornerRadius: pw * 0.5), with: .color(col.opacity(c.alpha * 0.86)))
                                    ctx.fill(Path(roundedRect: CGRect(x: cx - pw * 0.18, y: max(0, c.topY) + 4, width: max(2, pw * 0.36), height: max(4, hh - 8)), cornerRadius: 2), with: .color(Color.white.opacity(c.alpha * 0.65)))
                                }
                            }
                            #if canImport(UIKit)
                            if waterfallOn && !spImgs.isEmpty {
                                for sp in splashes {
                                    let t = min(1, max(0, sp.age / sp.maxAge)); let idx = min(spImgs.count - 1, Int(t * Double(spImgs.count - 1)))
                                    let sw = (58 + 38 * CGFloat(t)) * sp.scale; let sh = (40 + 30 * CGFloat(t)) * sp.scale
                                    ctx.opacity = max(0, 1.0 - pow(t, 1.4))
                                    ctx.draw(spImgs[idx], in: CGRect(x: sp.x - sw * 0.5, y: size.height - sh + 4, width: sw, height: sh))
                                }
                                ctx.opacity = 1.0
                            }
                            if waterfallOn {
                                for d in droplets {
                                    let op = max(0, 1.0 - d.life / d.maxLife)
                                    if d.isBubble, let b = bub { ctx.opacity = op * 0.85; ctx.draw(b, in: CGRect(x: d.x - d.r, y: d.y - d.r, width: d.r * 2, height: d.r * 2)) }
                                    else { ctx.fill(Path(ellipseIn: CGRect(x: d.x - d.r * 0.5, y: d.y - d.r * 0.5, width: d.r, height: d.r * 1.2)), with: .color(AppllamaTokens.Primitive.studioIce.opacity(op * 0.85))) }
                                }
                                ctx.opacity = 1.0
                            }
                            #endif
                        }
                        Text(player.isPlaying ? "Đang phát: \(player.activeScoreTitle) • Ô \(player.currentMeasure) • Thác nước 60fps" : (waterfallOn ? "Chế độ: Ngẫu hứng • Thác nước 60fps" : "Chế độ: Ngẫu hứng • Ánh sáng dịu"))
                            .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.90)).lineLimit(1)
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(AppllamaTokens.Primitive.studioRow1.opacity(0.84)).clipShape(Capsule(style: .continuous))
                            .padding(.top, 10)
                        // Bottom-left live Sustain Pedal badge matching PC
                        VStack {
                            Spacer()
                            HStack {
                                HStack(spacing: 5) {
                                    Image(systemName: "pianokeys.inverse").font(.caption2)
                                    Text(piano.sustainPedalDown ? "Pedal: Đang giữ ngân" : "Pedal: Nhả").font(.caption2.weight(.semibold))
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(AppllamaTokens.Primitive.studioRow1.opacity(piano.sustainPedalDown ? 0.94 : 0.65))
                                .foregroundStyle(piano.sustainPedalDown ? AppllamaTokens.Primitive.studioIce : .white.opacity(0.68))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(piano.sustainPedalDown ? AppllamaTokens.Primitive.sheetCursorBlue : AppllamaTokens.Primitive.studioBorder, lineWidth: 1))
                                Spacer()
                            }.padding(.leading, 12).padding(.bottom, 10)
                        }
                    }.frame(width: w, height: fallH)
                    WaterfallSynthesiaKeyboardBed(piano: piano, bars: [], playheadSec: 0, showLabels: false, width: w, height: keyH).frame(width: w, height: keyH)
                }
                .onChange(of: timeline.date) { now in stepEffects(now: now, w: w, fallH: fallH) }
            }
        }.frame(minHeight: edgeToEdge ? 280 : minH)
    }

    private func stepEffects(now: Date, w: CGFloat, fallH: CGFloat) {
        let dt = min(0.05, max(0.001, now.timeIntervalSince(lastTick))); lastTick = now
        let heldSet = Set(piano.activeHeldNotes.keys)
        for n in heldSet.subtracting(lastHeld) where waterfallOn {
            let (nx, nw) = WaterfallTimelineGeometry.noteFrameX(note: n, width: w)
            capsules.append(ImprovCapsule(note: n, isRightHand: n >= 60, bottomY: fallH - 24, topY: fallH - 38, alpha: 1.0, growing: true))
            splashes.append(ImprovSplash(x: nx + nw * 0.5, age: 0, maxAge: 0.44, scale: CGFloat.random(in: 0.72...1.05)))
            if droplets.count < 96 {
                droplets.append(ImprovDroplet(x: nx + nw * 0.5 + CGFloat.random(in: -14...14), y: fallH - 18, vx: CGFloat.random(in: -14...14), vy: CGFloat.random(in: -95 ... -48), r: CGFloat.random(in: 5...9), life: 0, maxLife: Double.random(in: 1.0...1.8), isBubble: true))
            }
        }
        for n in lastHeld.subtracting(heldSet) { for i in capsules.indices where capsules[i].note == n && capsules[i].growing { capsules[i].growing = false } }
        lastHeld = heldSet
        let rise: CGFloat = 210 * CGFloat(dt)
        capsules = capsules.compactMap { c in var nc = c; nc.topY -= rise; if !nc.growing { nc.bottomY -= rise }; if nc.topY < fallH * 0.25 { nc.alpha -= dt * 1.4 }; return (nc.bottomY < -20 || nc.alpha <= 0.02) ? nil : nc }
        splashes = splashes.compactMap { s in var ns = s; ns.age += dt; return ns.age >= ns.maxAge ? nil : ns }
        droplets = droplets.compactMap { d in var nd = d; nd.life += dt; if nd.life >= nd.maxLife { return nil }; if !nd.isBubble { nd.vy += 320 * CGFloat(dt) }; nd.x += nd.vx * CGFloat(dt); nd.y += nd.vy * CGFloat(dt); return nd.y > fallH + 4 ? nil : nd }
    }

    private func playDemoWave() {
        demoTask?.cancel()
        demoTask = Task { @MainActor in
            for n: UInt8 in [48, 55, 60, 64, 67, 71, 74] {
                if Task.isCancelled { break }
                piano.virtualNoteDown(note: n, velocity: 96)
                try? await Task.sleep(nanoseconds: 120_000_000)
                Task { @MainActor in try? await Task.sleep(nanoseconds: 900_000_000); piano.virtualNoteUp(note: n) }
            }
        }
    }
}
