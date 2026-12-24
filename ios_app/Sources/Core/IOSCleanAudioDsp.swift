import Foundation
import os.lock

enum IOSHeadphoneEqProfile: Int, CaseIterable, Identifiable {
    case sonyWf1000Xm5 = 0
    case sonyWhXb910N = 1
    case flatClean = 2

    var id: Int { rawValue }
    var shortLabel: String {
        switch self {
        case .sonyWf1000Xm5: return "Sony WF-1000XM5"
        case .sonyWhXb910N: return "Sony WH-XB910N"
        case .flatClean: return "Phẳng (-dB)"
        }
    }
}

private struct IOSBiquadFilter {
    var b0: Double = 1, b1: Double = 0, b2: Double = 0, a1: Double = 0, a2: Double = 0
    var z1L: Double = 0, z2L: Double = 0, z1R: Double = 0, z2R: Double = 0

    mutating func reset() { z1L = 0; z2L = 0; z1R = 0; z2R = 0 }

    mutating func setHighPass(sampleRate: Double, freq: Double, q: Double = 0.7071) {
        let w0 = 2.0 * Double.pi * freq / sampleRate
        let cosW = cos(w0), sinW = sin(w0), alpha = sinW / (2.0 * q), a0 = 1.0 + alpha
        b0 = ((1.0 + cosW) * 0.5) / a0; b1 = -(1.0 + cosW) / a0; b2 = b0
        a1 = (-2.0 * cosW) / a0; a2 = (1.0 - alpha) / a0
    }

    mutating func setLowShelf(sampleRate: Double, freq: Double, gainDb: Double, slope: Double = 0.85) {
        let a = pow(10.0, gainDb / 40.0), w0 = 2.0 * Double.pi * freq / sampleRate
        let cosW = cos(w0), sinW = sin(w0)
        let alpha = sinW * 0.5 * sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
        let sq = 2.0 * sqrt(a) * alpha
        let a0 = (a + 1.0) + (a - 1.0) * cosW + sq
        b0 = (a * ((a + 1.0) - (a - 1.0) * cosW + sq)) / a0
        b1 = (2.0 * a * ((a - 1.0) - (a + 1.0) * cosW)) / a0
        b2 = (a * ((a + 1.0) - (a - 1.0) * cosW - sq)) / a0
        a1 = (-2.0 * ((a - 1.0) + (a + 1.0) * cosW)) / a0
        a2 = ((a + 1.0) + (a - 1.0) * cosW - sq) / a0
    }

    mutating func setHighShelf(sampleRate: Double, freq: Double, gainDb: Double, slope: Double = 0.85) {
        let a = pow(10.0, gainDb / 40.0), w0 = 2.0 * Double.pi * freq / sampleRate
        let cosW = cos(w0), sinW = sin(w0)
        let alpha = sinW * 0.5 * sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
        let sq = 2.0 * sqrt(a) * alpha
        let a0 = (a + 1.0) - (a - 1.0) * cosW + sq
        b0 = (a * ((a + 1.0) + (a - 1.0) * cosW + sq)) / a0
        b1 = (-2.0 * a * ((a - 1.0) + (a + 1.0) * cosW)) / a0
        b2 = (a * ((a + 1.0) + (a - 1.0) * cosW - sq)) / a0
        a1 = (2.0 * ((a - 1.0) - (a + 1.0) * cosW)) / a0
        a2 = ((a + 1.0) - (a - 1.0) * cosW - sq) / a0
    }

    mutating func setPeak(sampleRate: Double, freq: Double, gainDb: Double, q: Double = 1.2) {
        let a = pow(10.0, gainDb / 40.0), w0 = 2.0 * Double.pi * freq / sampleRate
        let cosW = cos(w0), sinW = sin(w0), alpha = sinW / (2.0 * q), a0 = 1.0 + alpha / a
        b0 = (1.0 + alpha * a) / a0; b1 = (-2.0 * cosW) / a0; b2 = (1.0 - alpha * a) / a0
        a1 = (-2.0 * cosW) / a0; a2 = (1.0 - alpha / a) / a0
    }

    @inline(__always)
    mutating func process(_ l: inout Float, _ r: inout Float) {
        let dl = Double(l), dr = Double(r)
        let outL = b0 * dl + z1L; z1L = b1 * dl - a1 * outL + z2L; z2L = b2 * dl - a2 * outL
        let outR = b0 * dr + z1R; z1R = b1 * dr - a1 * outR + z2R; z2R = b2 * dr - a2 * outR
        l = Float(outL); r = Float(outR)
    }
}

/// Real-time lock-safe anti-clipping DSP chain (-3.0 dBFS Soft-Limiter + 30 Hz HPF + Sony EQ profiles).
final class IOSCleanAudioDsp {
    static let ceilingLinear: Float = 0.7071 // -3.0 dBFS True-Peak headroom
    private let sampleRate: Double
    private let lockPtr: UnsafeMutablePointer<os_unfair_lock_s>
    private var hp30 = IOSBiquadFilter()
    private var eq1 = IOSBiquadFilter()
    private var eq2 = IOSBiquadFilter()
    private var useEq2 = true
    private var activeProfile: IOSHeadphoneEqProfile = .sonyWf1000Xm5
    private var requestedProfile: IOSHeadphoneEqProfile = .sonyWf1000Xm5
    private var _antiClipEnabled = true
    private var _preampDb: Float = -4.5
    private var smoothGain: Float = 1.0
    private var _peakInDb: Float = -96
    private var _peakOutDb: Float = -96
    private var _gainReductionDb: Float = 0

    init(sampleRate: Double = 44_100.0) {
        self.sampleRate = sampleRate
        lockPtr = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
        lockPtr.initialize(to: os_unfair_lock_s())
        hp30.setHighPass(sampleRate: sampleRate, freq: 30.0)
        rebuildFilters(.sonyWf1000Xm5)
    }

    deinit { lockPtr.deinitialize(count: 1); lockPtr.deallocate() }

    var antiClipEnabled: Bool {
        get { os_unfair_lock_lock(lockPtr); defer { os_unfair_lock_unlock(lockPtr) }; return _antiClipEnabled }
        set { os_unfair_lock_lock(lockPtr); _antiClipEnabled = newValue; os_unfair_lock_unlock(lockPtr) }
    }

    var preampDb: Float {
        get { os_unfair_lock_lock(lockPtr); defer { os_unfair_lock_unlock(lockPtr) }; return _preampDb }
        set { os_unfair_lock_lock(lockPtr); _preampDb = max(-12, min(0, newValue)); os_unfair_lock_unlock(lockPtr) }
    }

    var profile: IOSHeadphoneEqProfile {
        get { os_unfair_lock_lock(lockPtr); defer { os_unfair_lock_unlock(lockPtr) }; return requestedProfile }
        set { os_unfair_lock_lock(lockPtr); requestedProfile = newValue; os_unfair_lock_unlock(lockPtr) }
    }

    func telemetry() -> (inDb: Float, outDb: Float, grDb: Float) {
        os_unfair_lock_lock(lockPtr); defer { os_unfair_lock_unlock(lockPtr) }
        return (_peakInDb, _peakOutDb, _gainReductionDb)
    }

    func reset() {
        os_unfair_lock_lock(lockPtr)
        hp30.reset(); eq1.reset(); eq2.reset()
        smoothGain = 1.0; _peakInDb = -96; _peakOutDb = -96; _gainReductionDb = 0
        os_unfair_lock_unlock(lockPtr)
    }

    private func rebuildFilters(_ p: IOSHeadphoneEqProfile) {
        activeProfile = p; eq1.reset(); eq2.reset()
        switch p {
        case .sonyWf1000Xm5:
            eq1.setLowShelf(sampleRate: sampleRate, freq: 120.0, gainDb: -2.5)
            eq2.setPeak(sampleRate: sampleRate, freq: 3200.0, gainDb: -1.5, q: 1.2)
            useEq2 = true
        case .sonyWhXb910N:
            eq1.setLowShelf(sampleRate: sampleRate, freq: 140.0, gainDb: -4.0, slope: 0.8)
            eq2.setHighShelf(sampleRate: sampleRate, freq: 8000.0, gainDb: -1.0)
            useEq2 = true
        case .flatClean:
            useEq2 = false
        }
    }

    func processPair(_ inL: Float, _ inR: Float, enabled: Bool, preampLin: Float) -> (Float, Float) {
        var l = inL.isFinite ? inL : 0, r = inR.isFinite ? inR : 0
        guard enabled else { return (max(-1, min(1, l)), max(-1, min(1, r))) }
        l *= preampLin; r *= preampLin
        hp30.process(&l, &r)
        if activeProfile != .flatClean { eq1.process(&l, &r) }
        if useEq2 { eq2.process(&l, &r) }
        let peak = max(abs(l), abs(r))
        let target: Float = peak > Self.ceilingLinear ? (Self.ceilingLinear / peak) : 1.0
        smoothGain = target < smoothGain ? (smoothGain + (target - smoothGain) * 0.25) : (smoothGain + (target - smoothGain) * 0.00035)
        return (Self.softLimit(l * smoothGain), Self.softLimit(r * smoothGain))
    }

    func processBlock(samples: UnsafePointer<Float>, sampleCount: Int, startFrame: Int, frames: Int, outL: UnsafeMutablePointer<Float>, outR: UnsafeMutablePointer<Float>) {
        os_unfair_lock_lock(lockPtr)
        if requestedProfile != activeProfile { rebuildFilters(requestedProfile) }
        let enabled = _antiClipEnabled
        let preampLin = powf(10.0, _preampDb / 20.0)
        var maxIn: Float = 1e-6, maxOut: Float = 1e-6, minGain: Float = 1.0
        for f in 0..<frames {
            let idx = (startFrame + f) * 2
            let inL = idx + 1 < sampleCount ? samples[idx] : 0
            let inR = idx + 1 < sampleCount ? samples[idx + 1] : 0
            let ai = max(abs(inL), abs(inR)); if ai > maxIn { maxIn = ai }
            let (ol, or) = processPair(inL, inR, enabled: enabled, preampLin: preampLin)
            if smoothGain < minGain { minGain = smoothGain }
            let ao = max(abs(ol), abs(or)); if ao > maxOut { maxOut = ao }
            outL[f] = ol; outR[f] = or
        }
        _peakInDb = Self.toDb(maxIn); _peakOutDb = Self.toDb(maxOut)
        _gainReductionDb = enabled ? Self.toDb(minGain) : 0
        os_unfair_lock_unlock(lockPtr)
    }

    @inline(__always) static func softLimit(_ x: Float) -> Float { ceilingLinear * tanhf(x / ceilingLinear) }
    private static func toDb(_ v: Float) -> Float { v <= 1e-5 ? -96 : 20.0 * log10f(v) }
}
