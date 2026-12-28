import Foundation

struct IOSParsedXmlMeasure {
    let num: Int
    let beatsDuration: Double
    let endBpm: Double
    let endFifths: Int
    var hasForwardRepeat: Bool = false
    var hasBackwardRepeat: Bool = false
    var endingNumbers: Set<Int> = []
    var stopsEnding: Bool = false
    var notes: [IOSRawScoreNote] = []
    var wedges: [IOSWedgeSpan] = []
    var dynEvents: [IOSRawDynEvent] = []
    var tempoEvents: [IOSRawTempoEvent] = []
    var pedals: [(beat: Double, down: Bool)] = []
}

/// 1:1 Swift port of PC MusicXmlRepeatAndOrnamentHelper.cs:
/// Expands <repeat> + <ending number="1|2"> passes and synthesizes diatonic <mordent/>, <inverted-mordent/>, and <trill-mark/>.
enum IOSMusicXmlRepeatAndOrnamentHelper {
    private static let majorScaleOffsets: [Int: [Int]] = buildMajorScales()

    private static func buildMajorScales() -> [Int: [Int]] {
        let pattern = [0, 2, 4, 5, 7, 9, 11]
        var dict: [Int: [Int]] = [:]
        for fifths in -7...7 {
            let root = ((fifths * 7) % 12 + 12) % 12
            dict[fifths] = pattern.map { (root + $0) % 12 }.sorted()
        }
        return dict
    }

    static func expandMeasurePasses(_ measures: [IOSParsedXmlMeasure]) -> [Int] {
        let n = measures.count
        if n == 0 { return [] }
        let hasAnyRepeat = measures.contains { $0.hasBackwardRepeat }
        if !hasAnyRepeat { return Array(0..<n) }

        var endingOwner = Array(repeating: 0, count: n)
        var activeEnding = 0
        for i in 0..<n {
            let nums = measures[i].endingNumbers
            if !nums.isEmpty { activeEnding = nums.contains(1) ? 1 : (nums.contains(2) ? 2 : 0) }
            endingOwner[i] = activeEnding
            if measures[i].stopsEnding || measures[i].hasBackwardRepeat { activeEnding = 0 }
        }

        var order: [Int] = []
        var repeatStartIdx = 0
        var takenBackward = Set<Int>()
        var idx = 0
        let maxPasses = n * 3 + 16

        while idx < n && order.count < maxPasses {
            let m = measures[idx]
            if m.hasForwardRepeat { repeatStartIdx = idx }

            if endingOwner[idx] == 1 && takenBackward.contains(repeatStartIdx) {
                var skip = idx + 1
                while skip < n && endingOwner[skip] == 1 { skip += 1 }
                idx = skip
                continue
            }

            order.append(idx)

            if m.hasBackwardRepeat && !takenBackward.contains(repeatStartIdx) {
                takenBackward.insert(repeatStartIdx)
                idx = repeatStartIdx
                continue
            }
            idx += 1
        }
        return order
    }

    static func unroll(measures: [IOSParsedXmlMeasure]) -> (
        notes: [IOSRawScoreNote], wedges: [IOSWedgeSpan], dyn: [IOSRawDynEvent],
        tempo: [IOSRawTempoEvent], pedals: [(beat: Double, down: Bool)], rawMeasures: [IOSRawMeasureDef]
    ) {
        let passOrder = expandMeasurePasses(measures)
        var outNotes: [IOSRawScoreNote] = []
        var outWedges: [IOSWedgeSpan] = []
        var outDyn: [IOSRawDynEvent] = []
        var outTempo: [IOSRawTempoEvent] = []
        var outPedals: [(beat: Double, down: Bool)] = []
        var outMeasures: [IOSRawMeasureDef] = []

        var beatCursor = 0.0
        var xmlOrder = 0
        var pedalOpen = false

        for pIdx in 0..<passOrder.count {
            let mIdx = passOrder[pIdx]
            let m = measures[mIdx]
            let isRepeatJump = pIdx > 0 && passOrder[pIdx] <= passOrder[pIdx - 1]
            if isRepeatJump && pedalOpen {
                outPedals.append((beatCursor, false))
                pedalOpen = false
            }

            for n in m.notes {
                xmlOrder += 1
                outNotes.append(IOSRawScoreNote(
                    measure: m.num, beat: beatCursor + n.beat, durBeats: n.durBeats,
                    midi: n.midi, isRh: n.isRh, voice: n.voice, targetBpm: n.targetBpm,
                    accent: n.accent, tenuto: n.tenuto, staccato: n.staccato,
                    fermata: n.fermata, inSlur: n.inSlur, arpeggio: n.arpeggio,
                    grace: n.grace, tieStart: n.tieStart, tieStop: n.tieStop, xmlOrder: xmlOrder
                ))
            }
            for w in m.wedges {
                outWedges.append(IOSWedgeSpan(startBeat: beatCursor + w.startBeat, endBeat: beatCursor + w.endBeat, deltaVel: w.deltaVel))
            }
            for d in m.dynEvents {
                outDyn.append(IOSRawDynEvent(beat: beatCursor + d.beat, vel: d.vel, symbol: d.symbol))
            }
            for t in m.tempoEvents {
                outTempo.append(IOSRawTempoEvent(beat: beatCursor + t.beat, bpm: t.bpm, gradual: t.gradual, symbol: t.symbol, labelVi: t.labelVi, trend: t.trend))
            }
            for p in m.pedals {
                outPedals.append((beatCursor + p.beat, p.down))
                pedalOpen = p.down
            }

            let endB = beatCursor + m.beatsDuration
            outMeasures.append(IOSRawMeasureDef(num: m.num, startBeat: beatCursor, endBeat: endB, targetBpm: m.endBpm, page: 1, x: 0, y: 0, w: 0, h: 0))
            beatCursor = endB
        }

        if pedalOpen { outPedals.append((beatCursor, false)) }
        return (outNotes, outWedges, outDyn, outTempo, outPedals, outMeasures)
    }

    static func diatonicNeighbor(midi: Int, fifths: Int, stepDelta: Int) -> UInt8 {
        let clampedFifths = min(7, max(-7, fifths))
        let scale = majorScaleOffsets[clampedFifths] ?? [0, 2, 4, 5, 7, 9, 11]
        let pc = ((midi % 12) + 12) % 12
        var bestIdx = 0; var bestDist = 99
        for i in 0..<scale.count {
            let d = min(abs(scale[i] - pc), 12 - abs(scale[i] - pc))
            if d < bestDist { bestDist = d; bestIdx = i }
        }
        let targetIdx = bestIdx + stepDelta
        var octShift = 0; var wrapped = targetIdx
        while wrapped < 0 { wrapped += 7; octShift -= 12 }
        while wrapped >= 7 { wrapped -= 7; octShift += 12 }
        let baseOct = midi - pc
        let candidate = baseOct + scale[wrapped] + octShift
        let adjusted: Int
        if stepDelta > 0 && candidate <= midi { adjusted = candidate + 12 }
        else if stepDelta < 0 && candidate >= midi { adjusted = candidate - 12 }
        else { adjusted = candidate }
        return UInt8(min(108, max(21, adjusted)))
    }

    static func synthesizeOrnamentNotes(
        base: IOSRawScoreNote, fifths: Int, hasTrill: Bool, hasMordent: Bool, hasInvMordent: Bool
    ) -> [IOSRawScoreNote] {
        if base.grace || base.tieStop || base.durBeats < 0.24 || (!hasTrill && !hasMordent && !hasInvMordent) {
            return [base]
        }
        if hasTrill {
            let upper = diatonicNeighbor(midi: Int(base.midi), fifths: fifths, stepDelta: 1)
            let stepB = base.durBeats >= 2.0 ? 0.25 : 0.1667
            let count = max(4, Int(floor(base.durBeats / stepB)))
            var curB = base.beat; let endB = base.beat + base.durBeats
            var out: [IOSRawScoreNote] = []
            for i in 0..<count {
                let isLast = i == count - 1
                let d = isLast ? max(0.08, endB - curB) : min(stepB, endB - curB)
                if d <= 0.02 { break }
                let pitch = (i % 2 == 0) ? base.midi : upper
                out.append(IOSRawScoreNote(
                    measure: base.measure, beat: curB, durBeats: d, midi: pitch, isRh: base.isRh, voice: base.voice,
                    targetBpm: base.targetBpm, accent: i == 0 && base.accent, tenuto: isLast && base.tenuto, staccato: false,
                    fermata: isLast && base.fermata, inSlur: true, arpeggio: i == 0 && base.arpeggio, grace: false,
                    tieStart: isLast && base.tieStart, tieStop: false
                ))
                curB += d
            }
            return out
        }
        let neighbor = diatonicNeighbor(midi: Int(base.midi), fifths: fifths, stepDelta: hasMordent ? -1 : 1)
        let w = min(0.125, base.durBeats * 0.22)
        let rem = max(0.08, base.durBeats - 2.0 * w)
        return [
            IOSRawScoreNote(measure: base.measure, beat: base.beat, durBeats: w, midi: base.midi, isRh: base.isRh, voice: base.voice, targetBpm: base.targetBpm, accent: base.accent, tenuto: false, staccato: false, fermata: false, inSlur: true, arpeggio: base.arpeggio, grace: false, tieStart: false, tieStop: false),
            IOSRawScoreNote(measure: base.measure, beat: base.beat + w, durBeats: w, midi: neighbor, isRh: base.isRh, voice: base.voice, targetBpm: base.targetBpm, accent: false, tenuto: false, staccato: false, fermata: false, inSlur: true, arpeggio: false, grace: false, tieStart: false, tieStop: false),
            IOSRawScoreNote(measure: base.measure, beat: base.beat + 2.0 * w, durBeats: rem, midi: base.midi, isRh: base.isRh, voice: base.voice, targetBpm: base.targetBpm, accent: false, tenuto: base.tenuto, staccato: base.staccato, fermata: base.fermata, inSlur: base.inSlur, arpeggio: false, grace: false, tieStart: base.tieStart, tieStop: false)
        ]
    }

    static func parseDirectionTempoAndWedges(
        words: [String], explicitTp: Double?, localBeat: Double, expectedM: Double,
        isStartOfPiece: Bool, baseBpm: Double, currentBpm: inout Double,
        hasOpenWedge: Bool, dirAddedWedge: inout Bool,
        mTempo: inout [IOSRawTempoEvent], mWedges: inout [IOSWedgeSpan]
    ) {
        var addedTempo = false
        for lw in words {
            if lw.contains("a tempo") || lw.contains("tempo i") {
                currentBpm = explicitTp ?? (baseBpm > 20 ? baseBpm : currentBpm)
                mTempo.append(IOSRawTempoEvent(beat: localBeat, bpm: currentBpm, gradual: false, symbol: "a tempo", labelVi: "Đúng nhịp", trend: 0)); addedTempo = true
            } else if lw.contains("molto rit") || lw.contains("rall") || lw.contains("allarg") {
                currentBpm = explicitTp ?? max(34.0, currentBpm * 0.78)
                mTempo.append(IOSRawTempoEvent(beat: localBeat, bpm: currentBpm, gradual: true, symbol: "rit.", labelVi: "Chậm dần", trend: -1)); addedTempo = true
            } else if lw.contains("rit") {
                currentBpm = explicitTp ?? max(38.0, currentBpm * 0.85)
                mTempo.append(IOSRawTempoEvent(beat: localBeat, bpm: currentBpm, gradual: true, symbol: "rit.", labelVi: "Chậm dần", trend: -1)); addedTempo = true
            } else if lw.contains("accel") || lw.contains("stringendo") {
                currentBpm = explicitTp ?? min(190.0, currentBpm * 1.12)
                mTempo.append(IOSRawTempoEvent(beat: localBeat, bpm: currentBpm, gradual: true, symbol: "accel.", labelVi: "Nhanh dần", trend: 1)); addedTempo = true
            }
            if !hasOpenWedge && !dirAddedWedge && (lw.contains("dim") || lw.contains("decresc")) {
                mWedges.append(IOSWedgeSpan(startBeat: localBeat, endBeat: localBeat + max(4.0, expectedM * 2), deltaVel: -16)); dirAddedWedge = true
            } else if !hasOpenWedge && !dirAddedWedge && lw.contains("cresc") {
                mWedges.append(IOSWedgeSpan(startBeat: localBeat, endBeat: localBeat + max(4.0, expectedM * 2), deltaVel: 16)); dirAddedWedge = true
            }
        }
        if !addedTempo, let expTp = explicitTp {
            let prev = currentBpm; currentBpm = expTp
            let tr = currentBpm < prev - 2.0 ? -1 : (currentBpm > prev + 2.0 ? 1 : 0)
            mTempo.append(IOSRawTempoEvent(
                beat: localBeat, bpm: currentBpm, gradual: abs(currentBpm - prev) >= 4.0 && !isStartOfPiece,
                symbol: isStartOfPiece ? "tempo" : (tr < 0 ? "rit." : (tr > 0 ? "accel." : "a tempo")),
                labelVi: isStartOfPiece ? "Đều nhịp" : (tr < 0 ? "Chậm dần" : (tr > 0 ? "Nhanh dần" : "Đúng nhịp")),
                trend: isStartOfPiece ? 0 : tr
            ))
        }
    }
}
