import Foundation
import os.lock
#if canImport(AVFoundation)
import AVFoundation
#endif

private struct PolyVoiceSlot {
    var active: Bool = false
    var note: UInt8 = 60
    var phase: Double = 0
    var phaseInc: Double = 0
    var velocityGain: Float = 0
    var ageSamples: Int = 0
    var decayFast: Float = 0.99985
    var decaySlow: Float = 0.99996
    var envFast: Float = 1
    var envSlow: Float = 1
    var releasing: Bool = false
    var waitingForPedal: Bool = false
    var releaseGain: Float = 1
    var residualSample: Float = 0
    var residualLeft: Int = 0
    var w1: Float = 0.6; var w2: Float = 0.3; var w3: Float = 0.18; var w4: Float = 0.1
    var w5: Float = 0.05; var w6: Float = 0.03; var w7: Float = 0.01; var w8: Float = 0
    var hammerLeft: Int = 0
    var lastOut: Float = 0
}

/// Real-time 24-voice polyphonic acoustic piano synthesizer (44.1 kHz, zero-pop ADSR, psychoacoustic bass boost).
final class PolyphonicPianoSynth: ObservableObject {
    @Published private(set) var activeRouteName: String = "Loa thiết bị"
    @Published private(set) var isBluetoothRoute: Bool = false

    private static let voiceCapacity = 48
    private static let sampleRate: Double = 44_100.0
    private let lockPtr: UnsafeMutablePointer<os_unfair_lock_s>
    private let voicesPtr: UnsafeMutablePointer<PolyVoiceSlot>
    private let pedalPtr: UnsafeMutablePointer<Bool>

    #if canImport(AVFoundation)
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var observers: [NSObjectProtocol] = []
    #endif

    init() {
        lockPtr = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
        lockPtr.initialize(to: os_unfair_lock_s())
        voicesPtr = UnsafeMutablePointer<PolyVoiceSlot>.allocate(capacity: Self.voiceCapacity)
        voicesPtr.initialize(repeating: PolyVoiceSlot(), count: Self.voiceCapacity)
        pedalPtr = UnsafeMutablePointer<Bool>.allocate(capacity: 1)
        pedalPtr.initialize(to: false)
        setupAudioEngine()
    }

    deinit {
        #if canImport(AVFoundation)
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        engine.stop()
        #endif
        pedalPtr.deinitialize(count: 1); pedalPtr.deallocate()
        voicesPtr.deinitialize(count: Self.voiceCapacity); voicesPtr.deallocate()
        lockPtr.deinitialize(count: 1); lockPtr.deallocate()
    }

    private func setupAudioEngine() {
        #if canImport(AVFoundation)
        configureSessionOnce()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1) else { return }
        let lPtr = lockPtr; let vPtr = voicesPtr; let cap = Self.voiceCapacity

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let firstBuf = abl.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let frames = Int(frameCount)
            os_unfair_lock_lock(lPtr)
            for f in 0..<frames {
                var sum: Float = 0
                for idx in 0..<cap where vPtr[idx].active { sum += Self.stepVoice(&vPtr[idx]) }
                firstBuf[f] = Float(tanh(Double(sum * 0.24)))
            }
            os_unfair_lock_unlock(lPtr)
            if abl.count > 1 {
                for ch in 1..<abl.count {
                    abl[ch].mData?.assumingMemoryBound(to: Float.self).update(from: firstBuf, count: frames)
                }
            }
            return noErr
        }
        sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        startEngineIfNeeded()

        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshRouteInfo(); self?.startEngineIfNeeded()
        })
        observers.append(nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.startEngineIfNeeded()
        })
        refreshRouteInfo()
        #endif
    }

    private func configureSessionOnce() {
        #if canImport(AVFoundation) && !os(macOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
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

    func noteOn(note: UInt8, velocity: UInt8) {
        guard (1...127).contains(velocity) else { noteOff(note: note); return }
        startEngineIfNeeded()
        let freq = 440.0 * pow(2.0, (Double(note) - 69.0) / 12.0)
        let normVel = pow(Float(velocity) / 127.0, 0.72)
        let isDeepBass = note < 48
        let isMidBass = note >= 48 && note < 60
        let bassGain: Float = isDeepBass ? 1.68 : (isMidBass ? 1.28 : 1.0)

        var slot = PolyVoiceSlot()
        slot.active = true; slot.note = note
        slot.phaseInc = (2.0 * Double.pi * freq) / Self.sampleRate
        slot.velocityGain = normVel * bassGain
        slot.decayFast = note < 52 ? 0.99993 : (note > 84 ? 0.99968 : 0.99984)
        slot.decaySlow = note < 52 ? 0.999982 : (note > 84 ? 0.99986 : 0.999955)
        slot.hammerLeft = isDeepBass ? 1100 : 520

        if isDeepBass {
            slot.w1 = 0.30; slot.w2 = 0.56; slot.w3 = 0.50; slot.w4 = 0.42
            slot.w5 = 0.34; slot.w6 = 0.25; slot.w7 = 0.17; slot.w8 = 0.11
        } else if isMidBass {
            slot.w1 = 0.50; slot.w2 = 0.42; slot.w3 = 0.30; slot.w4 = 0.20
            slot.w5 = 0.12; slot.w6 = 0.07; slot.w7 = 0.04; slot.w8 = 0.02
        } else {
            slot.w1 = 0.68; slot.w2 = 0.30; slot.w3 = 0.16; slot.w4 = 0.08
            slot.w5 = 0.04; slot.w6 = 0.02; slot.w7 = 0; slot.w8 = 0
        }
        let nyq = 18_000.0
        if freq * 3 >= nyq { slot.w3 = 0; slot.w4 = 0; slot.w5 = 0; slot.w6 = 0; slot.w7 = 0; slot.w8 = 0 }
        else if freq * 5 >= nyq { slot.w5 = 0; slot.w6 = 0; slot.w7 = 0; slot.w8 = 0 }
        else if freq * 8 >= nyq { slot.w8 = 0 }

        os_unfair_lock_lock(lockPtr)
        var idx = -1
        for i in 0..<Self.voiceCapacity where voicesPtr[i].active && voicesPtr[i].note == note { idx = i; break }
        if idx < 0 { for i in 0..<Self.voiceCapacity where !voicesPtr[i].active { idx = i; break } }
        if idx < 0 {
            var oldest = 0
            for i in 1..<Self.voiceCapacity where voicesPtr[i].ageSamples > voicesPtr[oldest].ageSamples { oldest = i }
            idx = oldest
        }
        let prevOut = voicesPtr[idx].active ? voicesPtr[idx].lastOut : 0
        slot.residualSample = prevOut; slot.residualLeft = prevOut != 0 ? 140 : 0
        voicesPtr[idx] = slot
        os_unfair_lock_unlock(lockPtr)
    }

    func noteOff(note: UInt8) {
        os_unfair_lock_lock(lockPtr)
        let pedal = pedalPtr.pointee
        for i in 0..<Self.voiceCapacity where voicesPtr[i].active && voicesPtr[i].note == note {
            if pedal { voicesPtr[i].waitingForPedal = true } else { voicesPtr[i].releasing = true }
        }
        os_unfair_lock_unlock(lockPtr)
    }

    func setSustainPedal(_ down: Bool) {
        os_unfair_lock_lock(lockPtr)
        pedalPtr.pointee = down
        if !down {
            for i in 0..<Self.voiceCapacity where voicesPtr[i].active && voicesPtr[i].waitingForPedal {
                voicesPtr[i].waitingForPedal = false; voicesPtr[i].releasing = true
            }
        }
        os_unfair_lock_unlock(lockPtr)
    }

    func panicAllNotesOff() {
        os_unfair_lock_lock(lockPtr)
        pedalPtr.pointee = false
        for i in 0..<Self.voiceCapacity where voicesPtr[i].active {
            voicesPtr[i].waitingForPedal = false; voicesPtr[i].releasing = true
        }
        os_unfair_lock_unlock(lockPtr)
    }

    @inline(__always)
    private static func stepVoice(_ v: inout PolyVoiceSlot) -> Float {
        v.ageSamples &+= 1
        v.phase += v.phaseInc
        if v.phase > 6.283185307179586 { v.phase -= 6.283185307179586 }

        let s1 = Float(sin(v.phase)); let twoC = 2.0 * Float(cos(v.phase))
        let s2 = twoC * s1; let s3 = twoC * s2 - s1; let s4 = twoC * s3 - s2
        let s5 = twoC * s4 - s3; let s6 = twoC * s5 - s4; let s7 = twoC * s6 - s5; let s8 = twoC * s7 - s6

        var wave = v.w1 * s1 + v.w2 * s2 + v.w3 * s3 + v.w4 * s4 + v.w5 * s5 + v.w6 * s6 + v.w7 * s7 + v.w8 * s8
        if v.hammerLeft > 0 {
            let h = Float(v.hammerLeft) / 1100.0
            wave += (0.16 * h * h) * (s4 + 0.55 * s7); v.hammerLeft -= 1
        }
        let attack: Float = v.ageSamples < 160 ? Float(0.5 * (1.0 - cos(Double.pi * Double(v.ageSamples) / 160.0))) : 1.0
        v.envFast *= v.decayFast; v.envSlow *= v.decaySlow
        let bodyEnv = 0.45 * v.envFast + 0.55 * v.envSlow

        if v.releasing {
            v.releaseGain *= 0.9982
            if v.releaseGain < 0.0008 { v.active = false; v.lastOut = 0; return 0 }
        } else if bodyEnv < 0.0008 {
            v.active = false; v.lastOut = 0; return 0
        }
        var out = wave * v.velocityGain * attack * bodyEnv * v.releaseGain
        if v.residualLeft > 0 {
            out += v.residualSample * (Float(v.residualLeft) / 140.0); v.residualLeft -= 1
        }
        v.lastOut = out
        return out
    }
}
