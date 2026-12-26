import Foundation

struct IOSRawScoreNote {
    let measure: Int; let beat: Double; let durBeats: Double; let midi: UInt8
    let isRh: Bool; let voice: Int; let targetBpm: Double
    let accent: Bool; let tenuto: Bool; let staccato: Bool
    let fermata: Bool; let inSlur: Bool; let arpeggio: Bool; let grace: Bool
    let tieStart: Bool; let tieStop: Bool
}

struct IOSRawMeasureDef {
    let num: Int; let startBeat: Double; let endBeat: Double; let targetBpm: Double
    let page: Int; let x: Double; let y: Double; let w: Double; let h: Double
}

struct IOSWedgeSpan { let startBeat: Double; let endBeat: Double; let deltaVel: Int }
struct IOSRawDynEvent { let beat: Double; let vel: Int; let symbol: String }
struct IOSRawTempoEvent { let beat: Double; let bpm: Double; let gradual: Bool; let symbol: String; let labelVi: String; let trend: Int }

/// 1:1 Swift port of PC PianoHumanizer.cs: beat-aligned dynamics (zero <backup> bleed),
/// multi-measure hairpins, smooth cubic rit./accel./rubato curve, melodic voicing, chord micro-roll & steady mode.
enum IOSPianoHumanizer {
    private static let gridStep: Double = 0.25

    static func compileExpressive(
        id: String, title: String, composer: String, keyAndMeter: String, baseBpm: Double,
        rawNotes: [IOSRawScoreNote], wedges: [IOSWedgeSpan], dynEvents: [IOSRawDynEvent],
        tempoEvents: [IOSRawTempoEvent], rawMeasures: [IOSRawMeasureDef],
        rawPedals: [(beat: Double, down: Bool)], engravedPages: [String], sections: [ScoreSectionDef]
    ) -> CompiledPianoScore {
        let safeBase = baseBpm > 20 ? baseBpm : 65.0
        let totalBeats = rawMeasures.last.map { max(4.0, $0.endBeat) } ?? 4.0
        let sortedDyn = dynEvents.sorted { $0.beat < $1.beat }
        let sortedWedges = wedges.sorted { $0.startBeat < $1.startBeat }
        let sortedTempo = tempoEvents.sorted { $0.beat < $1.beat }
        let fermataBeats = rawNotes.filter(\.fermata).map(\.beat)
        let beatToSec = buildTempoIntegrator(tempoEvents: sortedTempo, totalBeats: totalBeats, baseBpm: safeBase, fermataBeats: fermataBeats)

        func mapSec(_ beat: Double) -> Double {
            if beat <= 0 { return 0.0 }
            let idxF = beat / gridStep
            let i0 = Int(floor(idxF))
            if i0 >= beatToSec.count - 1 {
                let extra = beat - Double(beatToSec.count - 1) * gridStep
                let lastBpm = sortedTempo.last.map { max(28.0, $0.bpm) } ?? safeBase
                return (beatToSec.last ?? 0) + extra * (60.0 / lastBpm)
            }
            return beatToSec[i0] + (beatToSec[i0 + 1] - beatToSec[i0]) * (idxF - Double(i0))
        }

        let measures = rawMeasures.map { m in
            MeasureTimeline(measureNumber: m.num, startBeat: m.startBeat, endBeat: m.endBeat, startSec: mapSec(m.startBeat), endSec: mapSec(m.endBeat), page: m.page, normX: m.x, normY: m.y, normW: m.w, normH: m.h)
        }
        let pedals = rawPedals.sorted { $0.beat < $1.beat }.map { p in
            PedalEvent(beat: p.beat, sec: max(0, mapSec(p.beat) + (p.down ? 0.012 : -0.028)), down: p.down)
        }

        var topByGroup: [String: UInt8] = [:]
        var countByGroup: [String: Int] = [:]
        for r in rawNotes {
            let k = "\(r.measure)_\(Int((r.beat * 1000).rounded()))_\(r.isRh ? 1 : 0)"
            topByGroup[k] = max(topByGroup[k] ?? 0, r.midi)
            countByGroup[k, default: 0] += 1
        }
        let mStartLookup = Dictionary(uniqueKeysWithValues: rawMeasures.map { ($0.num, $0.startBeat) })

        var merged: [ExpressiveNoteEvent] = []
        merged.reserveCapacity(rawNotes.count)
        var openTie: [String: Int] = [:]
        var rollRank: [String: Int] = [:]
        var uid = 0

        for r in rawNotes.sorted(by: { $0.beat == $1.beat ? $0.midi < $1.midi : $0.beat < $1.beat }) {
            let s0 = max(0, mapSec(r.beat) - (r.grace ? 0.062 : 0))
            let rawDurSec = max(0.08, mapSec(r.beat + r.durBeats) - s0)
            let tieKey = "\(r.voice)_\(r.midi)"
            if r.tieStop, let prevIdx = openTie[tieKey] {
                let prev = merged[prevIdx]
                merged[prevIdx] = ExpressiveNoteEvent(id: prev.id, measureNumber: prev.measureNumber, startBeat: prev.startBeat, durationBeats: prev.durationBeats + r.durBeats, startSec: prev.startSec, durationSec: prev.durationSec + rawDurSec, midiNote: prev.midiNote, isRightHand: prev.isRightHand, voice: prev.voice, velocity: prev.velocity, isAccent: prev.isAccent)
                if !r.tieStart { openTie.removeValue(forKey: tieKey) }
                continue
            }

            let gKey = "\(r.measure)_\(Int((r.beat * 1000).rounded()))_\(r.isRh ? 1 : 0)"
            let chordCount = countByGroup[gKey] ?? 1
            let isTopRh = r.isRh && topByGroup[gKey] == r.midi
            let rk = rollRank[gKey] ?? 0
            rollRank[gKey] = rk + 1
            var rollDelay = r.arpeggio ? Double(rk) * 0.027 : (chordCount >= 2 ? Double(rk) * 0.006 : 0.0)
            if isTopRh && !r.arpeggio && chordCount >= 2 { rollDelay = max(0, rollDelay - 0.004) }

            let localBeat = r.beat - (mStartLookup[r.measure] ?? 0.0)
            let baseDyn = evalDynamicAtBeat(dynEvents: sortedDyn, wedges: sortedWedges, beat: r.beat)
            let metricPulse = abs(localBeat) < 0.06 ? 6 : (abs(localBeat - 2.0) < 0.06 ? 2 : -3)
            let voiceBal = r.isRh ? (isTopRh ? 14 : -5) : (abs(localBeat) < 0.06 || abs(localBeat - 2.0) < 0.06 ? -7 : -15)
            let contour = isTopRh ? min(6, max(-4, (Int(r.midi) - 66) / 6)) : 0
            let articVel = (r.accent ? 16 : 0) + (r.grace ? -14 : 0) + (r.staccato ? -4 : 0) + (r.tenuto ? 5 : 0)
            let vel = min(126, max(20, baseDyn + metricPulse + voiceBal + contour + articVel))

            let durMult = r.fermata ? 1.45 : (r.staccato ? 0.48 : ((r.inSlur || r.tenuto) ? 1.06 : 0.96))
            let startSec = max(0, s0 + rollDelay)
            let durSec = max(0.07, rawDurSec * durMult - rollDelay * 0.45)
            uid += 1
            merged.append(ExpressiveNoteEvent(id: uid, measureNumber: r.measure, startBeat: r.beat, durationBeats: r.durBeats, startSec: startSec, durationSec: durSec, midiNote: r.midi, isRightHand: r.isRh, voice: r.voice, velocity: UInt8(vel), isAccent: r.accent))
            if r.tieStart { openTie[tieKey] = merged.count - 1 }
        }

        let cues = buildExpressionCues(dynEvents: sortedDyn, wedges: sortedWedges, tempoEvents: sortedTempo, mapSec: mapSec)
        let ordered = merged.sorted { $0.startSec == $1.startSec ? $0.midiNote < $1.midiNote : $0.startSec < $1.startSec }
        return CompiledPianoScore(
            id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, baseBpm: safeBase,
            totalMeasures: measures.count, isFullMusicXml: !engravedPages.isEmpty || !rawMeasures.isEmpty,
            events: ordered, pedals: pedals, measures: measures, engravedPageNames: engravedPages,
            sections: sections, expressions: cues
        )
    }

    static func toSteadyPractice(_ src: CompiledPianoScore) -> CompiledPianoScore {
        let spb = 60.0 / max(30.0, src.baseBpm)
        let evs = src.events.map { e in
            ExpressiveNoteEvent(id: e.id, measureNumber: e.measureNumber, startBeat: e.startBeat, durationBeats: e.durationBeats, startSec: max(0, e.startBeat * spb), durationSec: max(0.07, e.durationBeats * spb * 0.96), midiNote: e.midiNote, isRightHand: e.isRightHand, voice: e.voice, velocity: UInt8(min(102, max(54, Int(e.velocity)))), isAccent: e.isAccent)
        }
        let peds = src.pedals.map { PedalEvent(beat: $0.beat, sec: max(0, $0.beat * spb), down: $0.down) }
        let ms = src.measures.map { MeasureTimeline(measureNumber: $0.measureNumber, startBeat: $0.startBeat, endBeat: $0.endBeat, startSec: $0.startBeat * spb, endSec: $0.endBeat * spb, page: $0.page, normX: $0.normX, normY: $0.normY, normW: $0.normW, normH: $0.normH) }
        let cues = src.expressions.map { ExpressionCue(beat: $0.beat, sec: max(0, $0.beat * spb), kind: $0.kind, symbol: $0.symbol, labelVi: $0.labelVi, targetVel: $0.targetVel, targetBpm: $0.targetBpm, trend: $0.trend) }
        return CompiledPianoScore(id: src.id, title: src.title, composer: src.composer, keyAndMeter: src.keyAndMeter, baseBpm: src.baseBpm, totalMeasures: src.totalMeasures, isFullMusicXml: src.isFullMusicXml, events: evs, pedals: peds, measures: ms, engravedPageNames: src.engravedPageNames, sections: src.sections, expressions: cues)
    }

    static func humanizeSimpleExercise(_ ex: PianoExerciseSpec) -> CompiledPianoScore {
        let baseBpm = Double(max(30, ex.defaultBpm))
        var notes: [IOSRawScoreNote] = []; var pedals: [(Double, Bool)] = []
        var dynEvents: [IOSRawDynEvent] = []; var wedges: [IOSWedgeSpan] = []
        var tempoEvents: [IOSRawTempoEvent] = [IOSRawTempoEvent(beat: 0, bpm: baseBpm, gradual: false, symbol: "tempo", labelVi: "Đều nhịp", trend: 0)]
        var beat = 0.0; var lastDyn = -1
        for st in ex.steps {
            let mNum = Int(beat / 4.0) + 1
            if !st.leftHand.isEmpty && abs(beat.truncatingRemainder(dividingBy: 2.0)) < 0.05 { pedals.append((beat, false)); pedals.append((beat, true)) }
            let phase = (mNum - 1) % 8
            let dyn = (phase <= 1) ? 65 : ((phase <= 3) ? 80 : ((phase <= 5) ? 96 : 72))
            if dyn != lastDyn { lastDyn = dyn; dynEvents.append(IOSRawDynEvent(beat: beat, vel: dyn, symbol: dyn >= 96 ? "f" : (dyn >= 80 ? "mf" : "mp"))) }
            for n in st.rightHand { notes.append(IOSRawScoreNote(measure: mNum, beat: beat, durBeats: st.beats, midi: n, isRh: true, voice: 1, targetBpm: baseBpm, accent: false, tenuto: false, staccato: false, fermata: false, inSlur: true, arpeggio: false, grace: false, tieStart: false, tieStop: false)) }
            for n in st.leftHand { notes.append(IOSRawScoreNote(measure: mNum, beat: beat, durBeats: st.beats, midi: n, isRh: false, voice: 2, targetBpm: baseBpm, accent: false, tenuto: false, staccato: false, fermata: false, inSlur: true, arpeggio: false, grace: false, tieStart: false, tieStop: false)) }
            beat += max(0.2, st.beats)
        }
        pedals.append((beat, false))
        let totalM = max(1, Int(ceil(beat / 4.0)))
        let measures = (1...totalM).map { IOSRawMeasureDef(num: $0, startBeat: Double(($0 - 1) * 4), endBeat: Double($0 * 4), targetBpm: baseBpm, page: 1, x: 0, y: 0, w: 0, h: 0) }
        if totalM >= 4 {
            wedges.append(IOSWedgeSpan(startBeat: Double((totalM - 2) * 4), endBeat: Double(totalM * 4), deltaVel: -16))
            tempoEvents.append(IOSRawTempoEvent(beat: Double((totalM - 2) * 4), bpm: baseBpm * 0.78, gradual: true, symbol: "rit.", labelVi: "Chậm dần", trend: -1))
        }
        let c = compileExpressive(id: ex.id, title: ex.title, composer: ex.composer, keyAndMeter: "\(ex.defaultBpm) BPM", baseBpm: baseBpm, rawNotes: notes, wedges: wedges, dynEvents: dynEvents, tempoEvents: tempoEvents, rawMeasures: measures, rawPedals: pedals, engravedPages: [], sections: [])
        return CompiledPianoScore(id: c.id, title: c.title, composer: c.composer, keyAndMeter: c.keyAndMeter, baseBpm: c.baseBpm, totalMeasures: c.totalMeasures, isFullMusicXml: false, events: c.events, pedals: c.pedals, measures: c.measures, engravedPageNames: [], sections: [], expressions: c.expressions)
    }

    private static func buildTempoIntegrator(tempoEvents: [IOSRawTempoEvent], totalBeats: Double, baseBpm: Double, fermataBeats: [Double]) -> [Double] {
        let steps = Int(ceil(totalBeats / gridStep)) + 2
        var outSec = Array(repeating: 0.0, count: steps)
        if tempoEvents.isEmpty {
            for i in 1..<steps {
                let b = Double(i - 1) * gridStep
                let rub = 1.0 + 0.028 * sin(Double.pi * (b.truncatingRemainder(dividingBy: 16.0) / 16.0))
                outSec[i] = outSec[i - 1] + gridStep * (60.0 / max(26.0, baseBpm * rub))
            }
            return outSec
        }
        var prevBpm = baseBpm; var tIdx = -1
        for i in 1..<steps {
            let b = Double(i - 1) * gridStep
            while tIdx + 1 < tempoEvents.count && tempoEvents[tIdx + 1].beat <= b + 0.0001 {
                prevBpm = tIdx >= 0 ? tempoEvents[tIdx].bpm : baseBpm; tIdx += 1
            }
            var bpm = baseBpm
            if tIdx >= 0 {
                let cur = tempoEvents[tIdx]
                let nextB = tIdx + 1 < tempoEvents.count ? min(tempoEvents[tIdx + 1].beat, cur.beat + 8.0) : min(totalBeats, cur.beat + 8.0)
                if cur.gradual && nextB > cur.beat + 0.25 && b < nextB {
                    let frac = min(1.0, max(0.0, (b - cur.beat) / (nextB - cur.beat)))
                    let s = frac * frac * (3.0 - 2.0 * frac)
                    bpm = prevBpm + (cur.bpm - prevBpm) * s
                } else { bpm = cur.bpm }
            }
            let rubato = 1.0 + 0.028 * sin(Double.pi * (b.truncatingRemainder(dividingBy: 16.0) / 16.0))
            let hold = fermataBeats.contains(where: { b >= $0 - 0.1 && b <= $0 + 0.6 }) ? 1.45 : 1.0
            outSec[i] = outSec[i - 1] + gridStep * (60.0 / max(26.0, bpm * rubato)) * hold
        }
        return outSec
    }

    private static func evalDynamicAtBeat(dynEvents: [IOSRawDynEvent], wedges: [IOSWedgeSpan], beat: Double) -> Int {
        var baseVel = 74; var lastDynBeat = -1.0
        for d in dynEvents {
            if d.beat > beat + 0.001 { break }
            baseVel = d.vel; lastDynBeat = d.beat
        }
        var delta = 0
        for w in wedges {
            if w.startBeat < lastDynBeat - 0.001 || w.startBeat > beat + 0.001 { continue }
            let t = beat <= w.endBeat ? min(1.0, max(0.0, (beat - w.startBeat) / max(0.5, w.endBeat - w.startBeat))) : 1.0
            delta += Int((t * Double(w.deltaVel)).rounded())
        }
        return min(124, max(24, baseVel + min(28, max(-28, delta))))
    }

    private static func buildExpressionCues(dynEvents: [IOSRawDynEvent], wedges: [IOSWedgeSpan], tempoEvents: [IOSRawTempoEvent], mapSec: (Double) -> Double) -> [ExpressionCue] {
        var list: [ExpressionCue] = []
        for d in dynEvents { list.append(ExpressionCue(beat: d.beat, sec: mapSec(d.beat), kind: "dyn", symbol: d.symbol, labelVi: dynLabelVi(d.symbol), targetVel: d.vel, targetBpm: 0, trend: 0)) }
        for w in wedges {
            let up = w.deltaVel >= 0
            list.append(ExpressionCue(beat: w.startBeat, sec: mapSec(w.startBeat), kind: "wedge", symbol: up ? "cresc." : "dim.", labelVi: up ? "Mạnh dần" : "Nhẹ dần", targetVel: 0, targetBpm: 0, trend: up ? 1 : -1))
            list.append(ExpressionCue(beat: w.endBeat, sec: mapSec(w.endBeat), kind: "wedge_end", symbol: "", labelVi: "", targetVel: 0, targetBpm: 0, trend: 0))
        }
        for t in tempoEvents { list.append(ExpressionCue(beat: t.beat, sec: mapSec(t.beat), kind: "tempo", symbol: t.symbol, labelVi: t.labelVi, targetVel: 0, targetBpm: t.bpm, trend: t.trend)) }
        return list.sorted { $0.sec == $1.sec ? $0.kind < $1.kind : $0.sec < $1.sec }
    }

    static func dynLabelVi(_ sym: String) -> String {
        switch sym {
        case "ppp": return "Cực nhẹ"
        case "pp": return "Rất nhẹ"
        case "p": return "Nhẹ tay"
        case "mp": return "Êm vừa"
        case "mf": return "Vừa phải"
        case "f": return "Nhấn mạnh"
        case "ff": return "Rất mạnh"
        case "fff": return "Cực mạnh"
        default: return "Vừa phải"
        }
    }
}
