import Foundation

private struct RawXmlNote {
    let measure: Int; let beat: Double; let durBeats: Double; let sec: Double; let durSec: Double
    let midi: UInt8; let isRh: Bool; let voice: Int; let baseVel: Int
    let accent: Bool; let arpeggio: Bool; let grace: Bool; let tieStart: Bool; let tieStop: Bool
}

private struct ScoreLayoutDoc: Decodable { let pages: [String]?; let measures: [String: ScoreLayoutBox]? }
private struct ScoreLayoutBox: Decodable { let page: Int; let x: Double; let y: Double; let w: Double; let h: Double }

final class MusicXmlScoreParser: NSObject, XMLParserDelegate {
    private static let stepSemi: [String: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
    private static let dynVel: [String: Int] = ["ppp": 28, "pp": 38, "p": 52, "mp": 66, "mf": 80, "f": 96, "ff": 110, "fff": 120]

    private var divisions: Double = 8; private var beatsPerMeasure: Int = 4; private var beatType: Int = 4
    private var currentBpm: Double = 65; private var baseBpm: Double = 0; private var beatCursor: Double = 0; private var secCursor: Double = 0
    private var currentDynVel: Int = 74; private var inCrescendo = false; private var inDiminuendo = false
    private var currentMeasureNum: Int = 0; private var mStartBeat: Double = 0; private var mStartSec: Double = 0
    private var posBeats: Double = 0; private var lastOnsetBeats: Double = 0; private var maxBeatsInMeasure: Double = 0
    private var inNote = false; private var inBackup = false; private var inForward = false
    private var inAttributes = false; private var inDynamics = false; private var textBuf = ""
    private var nGrace = false; private var nChord = false; private var nHasPitch = false
    private var nStep = "C"; private var nAlter = 0; private var nOct = 4; private var nDur: Double = 0
    private var nStaff = 1; private var nVoice = 1; private var nTieStart = false; private var nTieStop = false
    private var nAccent = false; private var nArpeggio = false; private var backupDur: Double = 0

    private var rawNotes: [RawXmlNote] = []
    private var pedals: [PedalEvent] = []
    private var measureStarts: [(num: Int, startB: Double, endB: Double, startS: Double, endS: Double)] = []

    static func resolveBundleUrl(name: String, ext: String, subdirs: [String?]) -> URL? {
        for sub in subdirs {
            if let u = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: sub) { return u }
        }
        return nil
    }

    static func loadFromBundle(
        id: String, title: String, composer: String, keyAndMeter: String,
        prefix: String, sections: [ScoreSectionDef]
    ) -> CompiledPianoScore? {
        guard let xmlUrl = resolveBundleUrl(name: prefix, ext: "musicxml", subdirs: ["Scores", nil]),
              let data = try? Data(contentsOf: xmlUrl) else { return nil }
        let parser = MusicXmlScoreParser()
        let xp = XMLParser(data: data)
        xp.delegate = parser
        guard xp.parse() else { return nil }
        var layout: ScoreLayoutDoc? = nil
        if let layUrl = resolveBundleUrl(name: "\(prefix).layout", ext: "json", subdirs: ["Scores/Engraved", "Engraved", nil]),
           let layData = try? Data(contentsOf: layUrl) {
            layout = try? JSONDecoder().decode(ScoreLayoutDoc.self, from: layData)
        }
        return parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: layout, sections: sections)
    }

    static func loadFromData(
        _ data: Data, id: String, title: String, composer: String,
        keyAndMeter: String, pagePaths: [String] = [], sections: [ScoreSectionDef] = []
    ) -> CompiledPianoScore? {
        let parser = MusicXmlScoreParser()
        let xp = XMLParser(data: data)
        xp.delegate = parser
        guard xp.parse(), !parser.measureStarts.isEmpty else { return nil }
        let autoSections: [ScoreSectionDef] = sections.isEmpty ? stride(from: 1, through: parser.measureStarts.count, by: 16).enumerated().map { idx, s in
            let e = min(parser.measureStarts.count, s + 15)
            let bpm = max(40, Int((parser.baseBpm > 0 ? parser.baseBpm : 65).rounded()))
            return ScoreSectionDef(id: "AUTO_\(idx + 1)", title: "Đoạn \(idx + 1)", rangeLabel: "Ô \(s)–\(e)", startMeasure: s, endMeasure: e, practiceBpm: bpm, guideTip: "Chia tự động mỗi ~16 ô nhịp để luyện chắc tay.")
        } : sections
        let compiled = parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: nil, sections: autoSections)
        guard !pagePaths.isEmpty else { return compiled }
        return CompiledPianoScore(id: compiled.id, title: compiled.title, composer: compiled.composer, keyAndMeter: compiled.keyAndMeter, baseBpm: compiled.baseBpm, totalMeasures: compiled.totalMeasures, isFullMusicXml: compiled.isFullMusicXml, events: compiled.events, pedals: compiled.pedals, measures: compiled.measures, engravedPageNames: pagePaths, sections: compiled.sections)
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName qName: String?, attributes attrs: [String: String]) {
        textBuf = ""
        switch name {
        case "measure":
            currentMeasureNum = Int(attrs["number"] ?? "") ?? (measureStarts.count + 1)
            mStartBeat = beatCursor; mStartSec = secCursor
            posBeats = 0; lastOnsetBeats = 0; maxBeatsInMeasure = 0
        case "attributes": inAttributes = true
        case "backup": inBackup = true; backupDur = 0
        case "forward": inForward = true; backupDur = 0
        case "dynamics": inDynamics = true
        case "sound":
            if let tStr = attrs["tempo"], let tp = Double(tStr), tp > 20 {
                currentBpm = tp
                if baseBpm <= 0 { baseBpm = tp }
            }
        case "wedge":
            let wt = attrs["type"] ?? ""
            if wt == "crescendo" { inCrescendo = true; inDiminuendo = false }
            else if wt == "diminuendo" { inDiminuendo = true; inCrescendo = false }
            else if wt == "stop" { inCrescendo = false; inDiminuendo = false }
        case "pedal":
            let pt = attrs["type"] ?? ""
            let pBeat = mStartBeat + posBeats
            let pSec = mStartSec + posBeats * (60.0 / currentBpm)
            if pt == "start" { pedals.append(PedalEvent(beat: pBeat, sec: pSec, down: true)) }
            else if pt == "stop" { pedals.append(PedalEvent(beat: pBeat, sec: max(0, pSec - 0.025), down: false)) }
            else if pt == "change" {
                pedals.append(PedalEvent(beat: pBeat, sec: max(0, pSec - 0.032), down: false))
                pedals.append(PedalEvent(beat: pBeat, sec: pSec + 0.012, down: true))
            }
        case "note":
            inNote = true; nGrace = false; nChord = false; nHasPitch = false
            nStep = "C"; nAlter = 0; nOct = 4; nDur = 0; nStaff = 1; nVoice = 1
            nTieStart = false; nTieStop = false; nAccent = false; nArpeggio = false
        case "grace": if inNote { nGrace = true }
        case "chord": if inNote { nChord = true }
        case "pitch": if inNote { nHasPitch = true }
        case "tie":
            if inNote {
                if attrs["type"] == "start" { nTieStart = true }
                if attrs["type"] == "stop" { nTieStop = true }
            }
        case "accent": if inNote { nAccent = true }
        case "arpeggiate": if inNote { nArpeggio = true }
        default:
            if inDynamics, let dv = Self.dynVel[name] { currentDynVel = dv }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { textBuf += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let val = textBuf.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "divisions": if inAttributes, let d = Double(val), d > 0 { divisions = d }
        case "beats": if inAttributes, let b = Int(val), b > 0 { beatsPerMeasure = b }
        case "beat-type": if inAttributes, let bt = Int(val), bt > 0 { beatType = bt }
        case "attributes": inAttributes = false
        case "dynamics": inDynamics = false
        case "duration":
            if let d = Double(val) {
                if inNote { nDur = d / max(1, divisions) }
                else if inBackup || inForward { backupDur = d / max(1, divisions) }
            }
        case "backup": posBeats = max(0, posBeats - backupDur); lastOnsetBeats = posBeats; inBackup = false
        case "forward":
            posBeats += backupDur; lastOnsetBeats = posBeats
            if posBeats > maxBeatsInMeasure { maxBeatsInMeasure = posBeats }
            inForward = false
        case "step": if inNote { nStep = val }
        case "alter": if inNote, let d = Double(val) { nAlter = Int(d) }
        case "octave": if inNote, let o = Int(val) { nOct = o }
        case "staff": if inNote, let s = Int(val) { nStaff = s }
        case "voice": if inNote, let v = Int(val) { nVoice = v }
        case "note": finishNote(); inNote = false
        case "measure":
            let expected = Double(beatsPerMeasure) * (4.0 / Double(max(1, beatType)))
            let lenB = maxBeatsInMeasure > 0 ? maxBeatsInMeasure : expected
            let endB = mStartBeat + lenB; let endS = mStartSec + lenB * (60.0 / currentBpm)
            measureStarts.append((currentMeasureNum, mStartBeat, endB, mStartSec, endS))
            beatCursor = endB; secCursor = endS
        default: break
        }
    }

    private func finishNote() {
        let durB = nGrace ? 0.12 : nDur
        let onsetLocal = nChord ? lastOnsetBeats : posBeats
        if !nChord && !nGrace {
            lastOnsetBeats = posBeats; posBeats += durB
            if posBeats > maxBeatsInMeasure { maxBeatsInMeasure = posBeats }
        }
        guard nHasPitch else { return }
        let midiInt = (nOct + 1) * 12 + (Self.stepSemi[nStep] ?? 0) + nAlter
        guard (21...108).contains(midiInt) else { return }
        let spb = 60.0 / currentBpm; let noteBeat = mStartBeat + onsetLocal
        let noteSec = max(0, mStartSec + onsetLocal * spb - (nGrace ? 0.06 : 0))
        let dynShift = inCrescendo ? Int(onsetLocal * 3.0) : (inDiminuendo ? -Int(onsetLocal * 2.5) : 0)
        rawNotes.append(RawXmlNote(
            measure: currentMeasureNum, beat: noteBeat, durBeats: durB, sec: noteSec,
            durSec: max(0.08, durB * spb), midi: UInt8(midiInt), isRh: nStaff == 1,
            voice: nVoice, baseVel: currentDynVel + dynShift, accent: nAccent,
            arpeggio: nArpeggio, grace: nGrace, tieStart: nTieStart, tieStop: nTieStop
        ))
    }

    private func compile(id: String, title: String, composer: String, keyAndMeter: String, layout: ScoreLayoutDoc?, sections: [ScoreSectionDef]) -> CompiledPianoScore {
        let measures: [MeasureTimeline] = measureStarts.map { m in
            let box = layout?.measures?["\(m.num)"]
            return MeasureTimeline(measureNumber: m.num, startBeat: m.startB, endBeat: m.endB, startSec: m.startS, endSec: m.endS, page: box?.page ?? 1, normX: box?.x ?? 0, normY: box?.y ?? 0, normW: box?.w ?? 0, normH: box?.h ?? 0)
        }
        var topPitch: [String: UInt8] = [:]
        for r in rawNotes {
            let k = "\(r.measure)_\(Int((r.beat * 1000).rounded()))_\(r.isRh ? 1 : 0)"
            topPitch[k] = max(topPitch[k] ?? 0, r.midi)
        }
        var merged: [ExpressiveNoteEvent] = []; var openTie: [String: Int] = [:]; var arpRank: [String: Int] = [:]; var uid = 0
        for r in rawNotes.sorted(by: { $0.sec == $1.sec ? $0.midi < $1.midi : $0.sec < $1.sec }) {
            let tk = "\(r.voice)_\(r.midi)"
            if r.tieStop, let idx = openTie[tk] {
                let p = merged[idx]
                merged[idx] = ExpressiveNoteEvent(id: p.id, measureNumber: p.measureNumber, startBeat: p.startBeat, durationBeats: p.durationBeats + r.durBeats, startSec: p.startSec, durationSec: p.durationSec + r.durSec, midiNote: p.midiNote, isRightHand: p.isRightHand, voice: p.voice, velocity: p.velocity, isAccent: p.isAccent)
                if !r.tieStart { openTie.removeValue(forKey: tk) }
                continue
            }
            let gk = "\(r.measure)_\(Int((r.beat * 1000).rounded()))_\(r.isRh ? 1 : 0)"
            var arpDelay = 0.0
            if r.arpeggio { let rk = arpRank[gk] ?? 0; arpRank[gk] = rk + 1; arpDelay = Double(rk) * 0.026 }
            let mStart = measures.isEmpty ? 0 : measures[min(max(0, r.measure - 1), measures.count - 1)].startBeat
            let localB = r.beat - mStart
            let metricBoost = abs(localB) < 0.05 ? 7 : (abs(localB - 2.0) < 0.05 ? 3 : -3)
            let voiceBoost = r.isRh ? (topPitch[gk] == r.midi ? 14 : -4) : (abs(localB) < 0.05 || abs(localB - 2.0) < 0.05 ? -5 : -13)
            let vel = min(122, max(26, r.baseVel + metricBoost + voiceBoost + (r.accent ? 15 : 0) + (r.grace ? -12 : 0)))
            uid += 1
            merged.append(ExpressiveNoteEvent(id: uid, measureNumber: r.measure, startBeat: r.beat, durationBeats: r.durBeats, startSec: r.sec + arpDelay, durationSec: max(0.08, r.durSec * 0.96 - arpDelay), midiNote: r.midi, isRightHand: r.isRh, voice: r.voice, velocity: UInt8(vel), isAccent: r.accent))
            if r.tieStart { openTie[tk] = merged.count - 1 }
        }
        let ordered = merged.sorted { $0.startSec == $1.startSec ? $0.midiNote < $1.midiNote : $0.startSec < $1.startSec }
        return CompiledPianoScore(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, baseBpm: baseBpm > 0 ? baseBpm : 65, totalMeasures: measures.count, isFullMusicXml: true, events: ordered, pedals: pedals.sorted { $0.sec < $1.sec }, measures: measures, engravedPageNames: layout?.pages ?? [], sections: sections)
    }

    static func fromSimpleExercise(_ ex: PianoExerciseSpec) -> CompiledPianoScore {
        let bpm = Double(max(30, ex.defaultBpm)), spb = 60.0 / bpm
        var beat = 0.0; var evs: [ExpressiveNoteEvent] = []; var peds: [PedalEvent] = []; var uid = 0
        for st in ex.steps {
            let durS = max(0.18, st.beats * spb * 0.92), mNum = Int(beat / 4.0) + 1
            if !st.leftHand.isEmpty && abs(beat.truncatingRemainder(dividingBy: 2.0)) < 0.05 {
                peds.append(PedalEvent(beat: beat, sec: max(0, beat * spb - 0.025), down: false))
                peds.append(PedalEvent(beat: beat, sec: beat * spb + 0.01, down: true))
            }
            let topRh = st.rightHand.max() ?? 0
            for n in st.rightHand { uid += 1; evs.append(ExpressiveNoteEvent(id: uid, measureNumber: mNum, startBeat: beat, durationBeats: st.beats, startSec: beat * spb, durationSec: durS, midiNote: n, isRightHand: true, voice: 1, velocity: n == topRh ? 92 : 76, isAccent: false)) }
            for n in st.leftHand { uid += 1; evs.append(ExpressiveNoteEvent(id: uid, measureNumber: mNum, startBeat: beat, durationBeats: st.beats, startSec: beat * spb, durationSec: durS, midiNote: n, isRightHand: false, voice: 2, velocity: 70, isAccent: false)) }
            beat += max(0.2, st.beats)
        }
        peds.append(PedalEvent(beat: beat, sec: beat * spb, down: false))
        let totalM = max(1, Int(ceil(beat / 4.0)))
        let ms = (1...totalM).map { m in MeasureTimeline(measureNumber: m, startBeat: Double((m - 1) * 4), endBeat: Double(m * 4), startSec: Double((m - 1) * 4) * spb, endSec: Double(m * 4) * spb, page: 1, normX: 0, normY: 0, normW: 0, normH: 0) }
        return CompiledPianoScore(id: ex.id, title: ex.title, composer: ex.composer, keyAndMeter: "\(ex.defaultBpm) BPM", baseBpm: bpm, totalMeasures: totalM, isFullMusicXml: false, events: evs, pedals: peds, measures: ms, engravedPageNames: [], sections: [])
    }
}
