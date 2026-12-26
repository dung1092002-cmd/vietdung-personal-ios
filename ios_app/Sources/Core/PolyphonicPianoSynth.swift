import Foundation
import os.lock
#if canImport(AVFoundation)
import AVFoundation
#endif

/// 64-voice Stereo Grand Piano synthesizer matching PC DesktopPianoSynth.cs.
final class PolyphonicPianoSynth: ObservableObject {
    @Published private(set) var activeRouteName: String = "Loa thiết bị"
    @Published private(set) var isBluetoothRoute: Bool = false
    @Published var bluetoothCleanHeadroom: Bool = true {
        didSet {
            os_unfair_lock_lock(lockPtr)
            statePtr.pointee.cleanHeadroom = bluetoothCleanHeadroom
            os_unfair_lock_unlock(lockPtr)
        }
    }

    private static let voiceCap = 64
    private static let sampleRate: Double = 44_100.0
    private static let delayL = 719
    private static let delayR = 1031
    private let lockPtr: UnsafeMutablePointer<os_unfair_lock_s>
    private let voicesPtr: UnsafeMutablePointer<PolyVoiceSlot>
    private let statePtr: UnsafeMutablePointer<AudioRenderState>
    private let roomLPtr: UnsafeMutablePointer<Float>
    private let roomRPtr: UnsafeMutablePointer<Float>

    #if canImport(AVFoundation)
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var observers: [NSObjectProtocol] = []
    #endif

    init() {
        lockPtr = .allocate(capacity: 1); lockPtr.initialize(to: os_unfair_lock_s())
        voicesPtr = .allocate(capacity: Self.voiceCap); voicesPtr.initialize(repeating: PolyVoiceSlot(), count: Self.voiceCap)
        statePtr = .allocate(capacity: 1); statePtr.initialize(to: AudioRenderState())
        roomLPtr = .allocate(capacity: Self.delayL); roomLPtr.initialize(repeating: 0, count: Self.delayL)
        roomRPtr = .allocate(capacity: Self.delayR); roomRPtr.initialize(repeating: 0, count: Self.delayR)
        setupAudioEngine()
    }

    deinit {
        #if canImport(AVFoundation)
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        engine.stop()
        #endif
        roomRPtr.deinitialize(count: Self.delayR); roomRPtr.deallocate()
        roomLPtr.deinitialize(count: Self.delayL); roomLPtr.deallocate()
        statePtr.deinitialize(count: 1); statePtr.deallocate()
        voicesPtr.deinitialize(count: Self.voiceCap); voicesPtr.deallocate()
        lockPtr.deinitialize(count: 1); lockPtr.deallocate()
    }

    private func setupAudioEngine() {
        #if canImport(AVFoundation)
        configureSessionOnce()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 2) else { return }
        let lPtr = lockPtr; let vPtr = voicesPtr; let stPtr = statePtr
        let rLPtr = roomLPtr; let rRPtr = roomRPtr
        let cap = Self.voiceCap; let dL = Self.delayL; let dR = Self.delayR

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard abl.count >= 1, let bufL = abl[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let bufR = (abl.count > 1 ? abl[1].mData?.assumingMemoryBound(to: Float.self) : nil) ?? bufL
            let frames = Int(frameCount); let hpAlpha: Float = 0.9954

            os_unfair_lock_lock(lPtr)
            var st = stPtr.pointee
            let ceiling: Float = st.cleanHeadroom ? 0.8913 : 0.98
            for f in 0..<frames {
                var sumL: Float = 0; var sumR: Float = 0; var active = 0
                for idx in 0..<cap where vPtr[idx].active {
                    active &+= 1
                    let s = PolyphonicPianoVoiceMath.stepVoice(&vPtr[idx])
                    sumL += s * vPtr[idx].gainL; sumR += s * vPtr[idx].gainR
                }
                var clickSample: Float = 0
                if st.clickLeft > 0 {
                    st.clickPhase += st.clickInc
                    clickSample = sinf(st.clickPhase) * st.clickAmp
                    st.clickAmp *= 0.9942; st.clickLeft -= 1
                }
                let refL = rLPtr[st.roomIdxL]; let refR = rRPtr[st.roomIdxR]
                rLPtr[st.roomIdxL] = sumL + refR * 0.27; rRPtr[st.roomIdxR] = sumR + refL * 0.27
                st.roomIdxL += 1; if st.roomIdxL >= dL { st.roomIdxL = 0 }
                st.roomIdxR += 1; if st.roomIdxR >= dR { st.roomIdxR = 0 }

                let polyScale: Float = active > 8 ? (1.0 / (1.0 + 0.022 * Float(active - 8))) : 1.0
                var rawL = (sumL * 0.86 + refL * 0.19) * 0.36 * polyScale + clickSample
                var rawR = (sumR * 0.86 + refR * 0.19) * 0.36 * polyScale + clickSample
                if st.cleanHeadroom {
                    let hL = hpAlpha * (st.hpOutL + rawL - st.hpInL); st.hpInL = rawL; st.hpOutL = hL; rawL = hL
                    let hR = hpAlpha * (st.hpOutR + rawR - st.hpInR); st.hpInR = rawR; st.hpOutR = hR; rawR = hR
                }
                let peak = max(abs(rawL), abs(rawR))
                let target: Float = peak > 0.88 ? (0.88 / peak) : 1.0
                st.smoothGain = target < st.smoothGain ? (st.smoothGain + (target - st.smoothGain) * 0.16) : (st.smoothGain + (target - st.smoothGain) * 0.0012)
                bufL[f] = ceiling * tanhf((rawL * st.smoothGain) / ceiling)
                bufR[f] = ceiling * tanhf((rawR * st.smoothGain) / ceiling)
            }
            stPtr.pointee = st
            os_unfair_lock_unlock(lPtr)
            return noErr
        }
        sourceNode = node; engine.attach(node); engine.connect(node, to: engine.mainMixerNode, format: format)
        startEngineIfNeeded()
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.refreshRouteInfo(); self?.startEngineIfNeeded() })
        observers.append(nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in self?.startEngineIfNeeded() })
        refreshRouteInfo()
        #endif
    }

    private func configureSessionOnce() {
        #if canImport(AVFoundation) && !os(macOS)
        let session = AVAudioSession.sharedInstance()
        let mix = UserDefaults.standard.bool(forKey: "vd2.audio.mixWithOthers")
        try? session.setCategory(.playback, mode: .default, options: mix ? [.mixWithOthers] : [])
        try? session.setPreferredSampleRate(Self.sampleRate)
        try? session.setPreferredIOBufferDuration(0.0058)
        try? session.setActive(true)
        #endif
    }

    func startEngineIfNeeded() {
        #if canImport(AVFoundation)
        if !engine.isRunning { configureSessionOnce(); try? engine.start() }
        #endif
    }

    func refreshRouteInfo() {
        #if canImport(AVFoundation) && !os(macOS)
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let names = outputs.map(\.portName).filter { !$0.isEmpty }
        let btTypes: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothLE, .bluetoothHFP]
        let hasBt = outputs.contains { btTypes.contains($0.portType) }
        DispatchQueue.main.async {
            self.activeRouteName = names.isEmpty ? "Loa thiết bị" : names.joined(separator: " + ")
            self.isBluetoothRoute = hasBt
        }
        #endif
    }

    func playMetronomeClick(strong: Bool) {
        startEngineIfNeeded()
        os_unfair_lock_lock(lockPtr)
        statePtr.pointee.clickPhase = 0
        statePtr.pointee.clickInc = Float(2.0 * Double.pi * (strong ? 1560.0 : 1040.0) / Self.sampleRate)
        statePtr.pointee.clickAmp = strong ? 0.34 : 0.22
        statePtr.pointee.clickLeft = 1100
        os_unfair_lock_unlock(lockPtr)
    }

    func noteOn(note: UInt8, velocity: UInt8) {
        guard (21...108).contains(note) else { return }
        guard velocity > 0 else { noteOff(note: note); return }
        startEngineIfNeeded()
        var slot = PolyphonicPianoVoiceMath.buildSlot(note: note, velocity: velocity, sampleRate: Self.sampleRate)

        os_unfair_lock_lock(lockPtr)
        var idx = -1
        for i in 0..<Self.voiceCap where voicesPtr[i].active && voicesPtr[i].note == note { idx = i; break }
        if idx < 0 { for i in 0..<Self.voiceCap where !voicesPtr[i].active { idx = i; break } }
        if idx < 0 {
            idx = 0
            for i in 1..<Self.voiceCap where voicesPtr[i].ageSamples > voicesPtr[idx].ageSamples { idx = i }
        }
        if voicesPtr[idx].active && voicesPtr[idx].lastOut != 0 {
            slot.residual = voicesPtr[idx].lastOut; slot.residualLeft = 120
        }
        voicesPtr[idx] = slot
        os_unfair_lock_unlock(lockPtr)
    }

    func noteOff(note: UInt8) {
        os_unfair_lock_lock(lockPtr)
        let pedal = statePtr.pointee.pedalDown
        for i in 0..<Self.voiceCap where voicesPtr[i].active && voicesPtr[i].note == note {
            if pedal { voicesPtr[i].waitingForPedal = true } else { voicesPtr[i].releasing = true }
        }
        os_unfair_lock_unlock(lockPtr)
    }

    func setSustainPedal(_ down: Bool) {
        os_unfair_lock_lock(lockPtr)
        statePtr.pointee.pedalDown = down
        if !down {
            for i in 0..<Self.voiceCap where voicesPtr[i].active && voicesPtr[i].waitingForPedal {
                voicesPtr[i].waitingForPedal = false; voicesPtr[i].releasing = true
            }
        }
        os_unfair_lock_unlock(lockPtr)
    }

    func panicAllNotesOff() {
        os_unfair_lock_lock(lockPtr)
        statePtr.pointee.pedalDown = false
        for i in 0..<Self.voiceCap where voicesPtr[i].active {
            voicesPtr[i].waitingForPedal = false; voicesPtr[i].releasing = true
        }
        os_unfair_lock_unlock(lockPtr)
    }
}
