import Foundation

struct ExpressiveNoteEvent: Identifiable, Hashable {
    let id: Int
    let measureNumber: Int
    let startBeat: Double
    let durationBeats: Double
    let startSec: Double
    let durationSec: Double
    let midiNote: UInt8
    let isRightHand: Bool
    let voice: Int
    let velocity: UInt8
    let isAccent: Bool
}

struct PedalEvent: Hashable {
    let beat: Double
    let sec: Double
    let down: Bool
}

struct MeasureTimeline: Identifiable, Hashable {
    var id: Int { measureNumber }
    let measureNumber: Int
    let startBeat: Double
    let endBeat: Double
    let startSec: Double
    let endSec: Double
    let page: Int
    let normX: Double
    let normY: Double
    let normW: Double
    let normH: Double
}

struct ScoreSectionDef: Identifiable, Hashable {
    let id: String
    let title: String
    let rangeLabel: String
    let startMeasure: Int
    let endMeasure: Int
    let practiceBpm: Int
    let guideTip: String
}

struct CompiledPianoScore: Identifiable, Hashable {
    let id: String
    let title: String
    let composer: String
    let keyAndMeter: String
    let baseBpm: Double
    let totalMeasures: Int
    let isFullMusicXml: Bool
    let events: [ExpressiveNoteEvent]
    let pedals: [PedalEvent]
    let measures: [MeasureTimeline]
    let engravedPageNames: [String]
    let sections: [ScoreSectionDef]

    var totalSec: Double {
        events.map { $0.startSec + $0.durationSec }.max() ?? 1.0
    }

    func sliceMeasures(start startM: Int, end endM: Int, subId: String, subTitle: String) -> CompiledPianoScore {
        let mList = measures.filter { $0.measureNumber >= startM && $0.measureNumber <= endM }
        guard let firstM = mList.first, let lastM = mList.last else { return self }
        let b0 = firstM.startBeat
        let s0 = firstM.startSec
        let sEnd = lastM.endSec

        var subEvents: [ExpressiveNoteEvent] = []
        var uid = 0
        for ev in events where ev.measureNumber >= startM && ev.measureNumber <= endM {
            uid += 1
            subEvents.append(ExpressiveNoteEvent(
                id: uid, measureNumber: ev.measureNumber,
                startBeat: max(0, ev.startBeat - b0), durationBeats: ev.durationBeats,
                startSec: max(0, ev.startSec - s0), durationSec: ev.durationSec,
                midiNote: ev.midiNote, isRightHand: ev.isRightHand,
                voice: ev.voice, velocity: ev.velocity, isAccent: ev.isAccent
            ))
        }

        var subPedals: [PedalEvent] = []
        if let prevPed = pedals.last(where: { $0.sec <= s0 }), prevPed.down {
            subPedals.append(PedalEvent(beat: 0, sec: 0, down: true))
        }
        for p in pedals where p.sec > s0 && p.sec <= sEnd + 0.05 {
            subPedals.append(PedalEvent(beat: max(0, p.beat - b0), sec: max(0, p.sec - s0), down: p.down))
        }
        subPedals.append(PedalEvent(beat: max(0, lastM.endBeat - b0), sec: max(0, sEnd - s0), down: false))

        let subMeasures = mList.map { m in
            MeasureTimeline(
                measureNumber: m.measureNumber,
                startBeat: max(0, m.startBeat - b0), endBeat: max(0, m.endBeat - b0),
                startSec: max(0, m.startSec - s0), endSec: max(0, m.endSec - s0),
                page: m.page, normX: m.normX, normY: m.normY, normW: m.normW, normH: m.normH
            )
        }

        return CompiledPianoScore(
            id: subId, title: subTitle, composer: composer, keyAndMeter: keyAndMeter,
            baseBpm: baseBpm, totalMeasures: mList.count, isFullMusicXml: isFullMusicXml,
            events: subEvents, pedals: subPedals, measures: subMeasures,
            engravedPageNames: engravedPageNames, sections: sections
        )
    }

    func toExerciseSpec() -> PianoExerciseSpec {
        var grouped: [Int: (rh: [UInt8], lh: [UInt8], beats: Double)] = [:]
        var order: [Int] = []
        for ev in events {
            let key = Int((ev.startBeat * 100.0).rounded())
            if grouped[key] == nil { order.append(key); grouped[key] = ([], [], ev.durationBeats) }
            if ev.isRightHand {
                if !grouped[key]!.rh.contains(ev.midiNote) { grouped[key]!.rh.append(ev.midiNote) }
            } else {
                if !grouped[key]!.lh.contains(ev.midiNote) { grouped[key]!.lh.append(ev.midiNote) }
            }
        }
        let steps = order.prefix(180).compactMap { k -> SongStep? in
            guard let g = grouped[k] else { return nil }
            return SongStep(rh: g.rh.sorted(), lh: g.lh.sorted(), beats: max(0.25, min(2.0, g.beats)))
        }
        return PianoExerciseSpec(
            id: id, title: title, composer: composer, tier: .twoHands,
            defaultBpm: Int(baseBpm.rounded()), scoreTiming: true,
            steps: steps.isEmpty ? [SongStep(rh: [60])] : steps, displayGuide: keyAndMeter
        )
    }
}
