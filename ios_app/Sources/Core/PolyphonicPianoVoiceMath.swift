import Foundation

struct PolyVoiceSlot {
    var active: Bool = false; var releasing: Bool = false; var waitingForPedal: Bool = false
    var note: UInt8 = 60; var ageSamples: Int = 0; var hammerLeft: Int = 0
    var residualLeft: Int = 0; var attackLen: Int = 130
    var phase: Double = 0; var phaseInc: Double = 0
    var phase2: Double = 0; var phaseInc2: Double = 0; var inharmB: Double = 0
    var gainL: Float = 0; var gainR: Float = 0
    var decayFast: Float = 0.999855; var decaySlow: Float = 0.999968
    var envFast: Float = 1; var envSlow: Float = 1; var releaseGain: Float = 1
    var residual: Float = 0; var lastOut: Float = 0
    var w1: Float = 0.7; var w2: Float = 0.28; var w3: Float = 0.15
    var w4: Float = 0.08; var w5: Float = 0.02; var w6: Float = 0.01
    var h4: Float = 1.0; var h6: Float = 0.55
}

struct AudioRenderState {
    var pedalDown: Bool = false
    var cleanHeadroom: Bool = true
    var smoothGain: Float = 1.0
    var hpInL: Float = 0; var hpOutL: Float = 0
    var hpInR: Float = 0; var hpOutR: Float = 0
    var roomIdxL: Int = 0; var roomIdxR: Int = 0
    var clickLeft: Int = 0; var clickPhase: Float = 0; var clickInc: Float = 0; var clickAmp: Float = 0
}

enum PolyphonicPianoVoiceMath {
    static func buildSlot(note: UInt8, velocity: UInt8, sampleRate: Double) -> PolyVoiceSlot {
        let nInt = Int(note)
        let freq = 440.0 * pow(2.0, (Double(nInt) - 69.0) / 12.0)
        let detune = nInt < 48 ? 1.00042 : (nInt < 72 ? 1.00056 : 1.00068)
        let inharmB = nInt < 48 ? 0.00009 : (nInt < 72 ? 0.00028 : 0.00072)
        let vNorm = Double(min(127, max(1, Int(velocity)))) / 127.0
        let normVel = Float(pow(vNorm, 1.72))
        let bright = min(1.38, max(0.14, Float(pow(vNorm, 1.85)) * 1.48))
        let warmth: Float = vNorm < 0.45 ? 1.12 : 1.0
        let attackLen = Int((250.0 - 185.0 * vNorm).rounded())
        let deep = nInt < 48; let mid = nInt >= 48 && nInt < 60
        let master = normVel * (deep ? 1.56 : (mid ? 1.24 : 1.02))
        let pan = min(0.40, max(-0.40, Float(nInt - 64) / 46.0))

        var slot = PolyVoiceSlot()
        slot.active = true; slot.note = note
        slot.phaseInc = (2.0 * Double.pi * freq) / sampleRate
        slot.phaseInc2 = (2.0 * Double.pi * freq * detune) / sampleRate
        slot.inharmB = inharmB
        slot.gainL = master * (0.72 - pan * 0.35); slot.gainR = master * (0.72 + pan * 0.35)
        slot.attackLen = attackLen; slot.hammerLeft = Int(Float(deep ? 900 : 480) * bright)
        slot.decayFast = nInt < 52 ? 0.999935 : (nInt > 84 ? 0.99972 : 0.999855)
        slot.decaySlow = nInt < 52 ? 0.999986 : (nInt > 84 ? 0.99989 : 0.999968)
        slot.w1 = (deep ? 0.34 : (mid ? 0.52 : 0.70)) * warmth
        slot.w2 = (deep ? 0.52 : (mid ? 0.38 : 0.28)) * (0.82 + 0.24 * bright)
        slot.w3 = freq * 3 < 19_500.0 ? (deep ? 0.46 : (mid ? 0.26 : 0.15)) * bright : 0
        slot.w4 = freq * 4 < 19_500.0 ? (deep ? 0.34 : (mid ? 0.16 : 0.08)) * bright : 0
        slot.w5 = freq * 5 < 19_500.0 ? (deep ? 0.24 : (mid ? 0.06 : 0.02)) * bright : 0
        slot.w6 = freq * 6 < 19_500.0 ? (deep ? 0.14 : (mid ? 0.03 : 0.01)) * bright : 0
        slot.h4 = freq * 4 < 19_500.0 ? 1.0 : 0; slot.h6 = freq * 6 < 19_500.0 ? 0.55 : 0
        return slot
    }

    @inline(__always)
    static func stepVoice(_ v: inout PolyVoiceSlot) -> Float {
        v.ageSamples &+= 1; v.phase += v.phaseInc; v.phase2 += v.phaseInc2
        if v.phase > 6.283185307179586 { v.phase -= 6.283185307179586 }
        if v.phase2 > 6.283185307179586 { v.phase2 -= 6.283185307179586 }
        let s1a = Float(sin(v.phase)); let s1b = Float(sin(v.phase2))
        let s1 = 0.62 * s1a + 0.38 * s1b
        let s2 = 0.65 * (2.0 * Float(cos(v.phase)) * s1a) + 0.35 * Float(sin(2.0 * v.phase2))
        let s3 = Float(sin(v.phase * (3.0 + v.inharmB * 6.0)))
        let s4 = Float(sin(v.phase * (4.0 + v.inharmB * 14.0)))
        let s5 = Float(sin(v.phase * (5.0 + v.inharmB * 24.0)))
        let s6 = Float(sin(v.phase * (6.0 + v.inharmB * 36.0)))
        var wave = v.w1 * s1 + v.w2 * s2 + v.w3 * s3 + v.w4 * s4 + v.w5 * s5 + v.w6 * s6
        if v.hammerLeft > 0 {
            let h = Float(v.hammerLeft) / 820.0
            wave += (0.14 * h * h) * (v.h4 * s4 + v.h6 * s6); v.hammerLeft -= 1
        }
        let atkLen = max(1, v.attackLen)
        let atk: Float = v.ageSamples < atkLen ? Float(0.5 * (1.0 - cos(Double.pi * Double(v.ageSamples) / Double(atkLen)))) : 1.0
        v.envFast *= v.decayFast; v.envSlow *= v.decaySlow
        let body = 0.42 * v.envFast + 0.58 * v.envSlow
        if v.releasing {
            v.releaseGain *= 0.9985
            if v.releaseGain < 0.0006 { v.active = false; v.lastOut = 0; return 0 }
        } else if body < 0.0006 { v.active = false; v.lastOut = 0; return 0 }
        var val = wave * atk * body * v.releaseGain
        if v.residualLeft > 0 { val += v.residual * (Float(v.residualLeft) / 120.0); v.residualLeft -= 1 }
        v.lastOut = val
        return val
    }
}
