import Foundation

private struct ScoreLayoutDoc: Decodable { let pages: [String]?; let measures: [String: ScoreLayoutBox]? }
private struct ScoreLayoutBox: Decodable { let page: Int; let x: Double; let y: Double; let w: Double; let h: Double }

/// 1:1 Swift port of PC MusicXmlScoreParser.cs delegating to IOSPianoHumanizer.compileExpressive.
final class MusicXmlScoreParser: NSObject, XMLParserDelegate {
    private static let stepSemi: [String: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
    private static let dynVel: [String: Int] = ["ppp": 26, "pp": 36, "p": 50, "mp": 65, "mf": 80, "f": 98, "ff": 114, "fff": 124]

    private var divisions: Double = 8; private var beatsPerMeasure: Int = 4; private var beatType: Int = 4
    private var currentBpm: Double = 65; private var baseBpm: Double = 0; private var beatCursor: Double = 0
    private var currentMeasureNum: Int = 0; private var mStartBeat: Double = 0
    private var posBeats: Double = 0; private var lastOnsetBeats: Double = 0; private var maxBeatsInMeasure: Double = 0
    private var slurDepth: Int = 0; private var activeWedgeStart: Double? = nil; private var activeWedgeDelta: Int = 0

    private var inNote = false; private var inBackup = false; private var inForward = false
    private var inAttributes = false; private var inDirection = false; private var inDynamics = false
    private var dirExplicitTp: Double? = nil; private var dirWords: [String] = []; private var dirAddedWedge = false
    private var textBuf = ""
    private var nGrace = false; private var nChord = false; private var nHasPitch = false
    private var nStep = "C"; private var nAlter = 0; private var nOct = 4; private var nDur: Double = 0
    private var nStaff = 1; private var nVoice = 1; private var nVoiceExplicit = false
    private var nTieStart = false; private var nTieStop = false
    private var nAccent = false; private var nTenuto = false; private var nStaccato = false
    private var nFermata = false; private var nArpeggio = false; private var backupDur: Double = 0

    private var rawNotes: [IOSRawScoreNote] = []
    private var rawWedges: [IOSWedgeSpan] = []
    private var rawDynEvents: [IOSRawDynEvent] = []
    private var rawTempoEvents: [IOSRawTempoEvent] = []
    private var rawPedals: [(beat: Double, down: Bool)] = []
    private var rawMeasures: [IOSRawMeasureDef] = []

    static func resolveBundleUrl(name: String, ext: String, subdirs: [String?]) -> URL? {
        subdirs.lazy.compactMap { Bundle.main.url(forResource: name, withExtension: ext, subdirectory: $0) }.first
    }

    static func loadFromBundle(id: String, title: String, composer: String, keyAndMeter: String, prefix: String, sections: [ScoreSectionDef]) -> CompiledPianoScore? {
        guard let xmlUrl = resolveBundleUrl(name: prefix, ext: "musicxml", subdirs: ["Scores", nil]),
              let data = try? Data(contentsOf: xmlUrl) else { return nil }
        let parser = MusicXmlScoreParser()
        let xp = XMLParser(data: data); xp.delegate = parser
        guard xp.parse(), !parser.rawMeasures.isEmpty else { return nil }
        var layout: ScoreLayoutDoc? = nil
        if let layUrl = resolveBundleUrl(name: "\(prefix).layout", ext: "json", subdirs: ["Scores/Engraved", "Engraved", nil]),
           let layData = try? Data(contentsOf: layUrl) {
            layout = try? JSONDecoder().decode(ScoreLayoutDoc.self, from: layData)
        }
        return parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: layout, pagePaths: layout?.pages ?? [], sections: sections)
    }

    static func loadFromData(_ data: Data, id: String, title: String, composer: String, keyAndMeter: String, pagePaths: [String] = [], sections: [ScoreSectionDef] = []) -> CompiledPianoScore? {
        let parser = MusicXmlScoreParser()
        let xp = XMLParser(data: data); xp.delegate = parser
        guard xp.parse(), !parser.rawMeasures.isEmpty else { return nil }
        let autoSections: [ScoreSectionDef] = sections.isEmpty ? stride(from: 1, through: parser.rawMeasures.count, by: 16).enumerated().map { idx, s in
            let e = min(parser.rawMeasures.count, s + 15)
            let bpm = max(40, Int((parser.baseBpm > 0 ? parser.baseBpm : 65).rounded()))
            return ScoreSectionDef(id: "AUTO_\(idx + 1)", title: "Đoạn \(idx + 1)", rangeLabel: "Ô \(s)–\(e)", startMeasure: s, endMeasure: e, practiceBpm: bpm, guideTip: "Chia tự động mỗi ~16 ô nhịp để luyện chắc tay.")
        } : sections
        return parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: nil, pagePaths: pagePaths, sections: autoSections)
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName qName: String?, attributes attrs: [String: String]) {
        textBuf = ""
        let dirBeat = mStartBeat + posBeats
        switch name {
        case "measure":
            currentMeasureNum = Int(attrs["number"] ?? "") ?? (rawMeasures.count + 1)
            mStartBeat = beatCursor; posBeats = 0; lastOnsetBeats = 0; maxBeatsInMeasure = 0
        case "attributes": inAttributes = true
        case "direction":
            inDirection = true; dirExplicitTp = nil; dirWords.removeAll(keepingCapacity: true); dirAddedWedge = false
        case "backup": inBackup = true; backupDur = 0
        case "forward": inForward = true; backupDur = 0
        case "dynamics": inDynamics = true
        case "sound":
            if let tStr = attrs["tempo"], let tp = Double(tStr), tp > 20 {
                if baseBpm <= 0 { baseBpm = tp }
                if inDirection { dirExplicitTp = tp }
                else {
                    let tr = tp < currentBpm - 2 ? -1 : (tp > currentBpm + 2 ? 1 : 0)
                    currentBpm = tp
                    rawTempoEvents.append(IOSRawTempoEvent(beat: dirBeat, bpm: tp, gradual: tr < 0 && dirBeat > 0.1, symbol: tr < 0 ? "rit." : (tr > 0 ? "accel." : "tempo"), labelVi: tr < 0 ? "Chậm dần" : (tr > 0 ? "Nhanh dần" : "Đúng nhịp"), trend: tr))
                }
            }
        case "wedge":
            if !dirAddedWedge {
                let wt = attrs["type"] ?? ""
                if wt == "crescendo" { activeWedgeStart = dirBeat; activeWedgeDelta = 18 }
                else if wt == "diminuendo" { activeWedgeStart = dirBeat; activeWedgeDelta = -16 }
                else if wt == "stop", let ws = activeWedgeStart {
                    rawWedges.append(IOSWedgeSpan(startBeat: ws, endBeat: max(ws + 0.5, dirBeat), deltaVel: activeWedgeDelta))
                    activeWedgeStart = nil
                }
            }
        case "pedal":
            let pt = attrs["type"] ?? ""
            if pt == "start" { rawPedals.append((dirBeat, true)) }
            else if pt == "stop" { rawPedals.append((dirBeat, false)) }
            else if pt == "change" { rawPedals.append((dirBeat, false)); rawPedals.append((dirBeat, true)) }
        case "note":
            inNote = true; nGrace = false; nChord = false; nHasPitch = false
            nStep = "C"; nAlter = 0; nOct = 4; nDur = 0; nStaff = 1; nVoice = 1; nVoiceExplicit = false
            nTieStart = false; nTieStop = false; nAccent = false; nTenuto = false
            nStaccato = false; nFermata = false; nArpeggio = false
        case "grace": if inNote { nGrace = true }
        case "chord": if inNote { nChord = true }
        case "pitch": if inNote { nHasPitch = true }
        case "tie":
            if inNote {
                if attrs["type"] == "start" { nTieStart = true }
                if attrs["type"] == "stop" { nTieStop = true }
            }
        case "slur":
            if inNote {
                let st = attrs["type"] ?? ""
                if st == "start" { slurDepth += 1 }
                else if st == "stop" && slurDepth > 0 { slurDepth -= 1 }
            }
        case "accent", "strong-accent": if inNote { nAccent = true }
        case "tenuto": if inNote { nTenuto = true }
        case "staccato": if inNote { nStaccato = true }
        case "fermata": if inNote { nFermata = true }
        case "arpeggiate": if inNote { nArpeggio = true }
        default:
            if inDynamics, let dv = Self.dynVel[name] {
                rawDynEvents.append(IOSRawDynEvent(beat: dirBeat, vel: dv, symbol: name))
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { textBuf += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let val = textBuf.trimmingCharacters(in: .whitespacesAndNewlines)
        let dirBeat = mStartBeat + posBeats
        let expectedM = Double(beatsPerMeasure) * (4.0 / Double(max(1, beatType)))
        switch name {
        case "divisions": if inAttributes, let d = Double(val), d > 0 { divisions = d }
        case "beats": if inAttributes, let b = Int(val), b > 0 { beatsPerMeasure = b }
        case "beat-type": if inAttributes, let bt = Int(val), bt > 0 { beatType = bt }
        case "attributes": inAttributes = false
        case "dynamics": inDynamics = false
        case "words":
            if inDirection && !val.isEmpty { dirWords.append(val.lowercased()) }
        case "direction":
            var dirAddedTempo = false
            for lw in dirWords {
                if lw.contains("a tempo") || lw.contains("tempo i") {
                    currentBpm = dirExplicitTp ?? (baseBpm > 20 ? baseBpm : currentBpm)
                    rawTempoEvents.append(IOSRawTempoEvent(beat: dirBeat, bpm: currentBpm, gradual: false, symbol: "a tempo", labelVi: "Đúng nhịp", trend: 0)); dirAddedTempo = true
                } else if lw.contains("molto rit") || lw.contains("rall") || lw.contains("allarg") {
                    currentBpm = dirExplicitTp ?? max(34.0, currentBpm * 0.78)
                    rawTempoEvents.append(IOSRawTempoEvent(beat: dirBeat, bpm: currentBpm, gradual: true, symbol: "rit.", labelVi: "Chậm dần", trend: -1)); dirAddedTempo = true
                } else if lw.contains("rit") {
                    currentBpm = dirExplicitTp ?? max(38.0, currentBpm * 0.85)
                    rawTempoEvents.append(IOSRawTempoEvent(beat: dirBeat, bpm: currentBpm, gradual: true, symbol: "rit.", labelVi: "Chậm dần", trend: -1)); dirAddedTempo = true
                } else if lw.contains("accel") || lw.contains("stringendo") {
                    currentBpm = dirExplicitTp ?? min(190.0, currentBpm * 1.12)
                    rawTempoEvents.append(IOSRawTempoEvent(beat: dirBeat, bpm: currentBpm, gradual: true, symbol: "accel.", labelVi: "Nhanh dần", trend: 1)); dirAddedTempo = true
                }
                if activeWedgeStart == nil && !dirAddedWedge && (lw.contains("dim") || lw.contains("decresc")) {
                    rawWedges.append(IOSWedgeSpan(startBeat: dirBeat, endBeat: dirBeat + max(4.0, expectedM * 2), deltaVel: -16)); dirAddedWedge = true
                } else if activeWedgeStart == nil && !dirAddedWedge && lw.contains("cresc") {
                    rawWedges.append(IOSWedgeSpan(startBeat: dirBeat, endBeat: dirBeat + max(4.0, expectedM * 2), deltaVel: 16)); dirAddedWedge = true
                }
            }
            if !dirAddedTempo, let expTp = dirExplicitTp {
                let prev = currentBpm; currentBpm = expTp
                let tr = currentBpm < prev - 2.0 ? -1 : (currentBpm > prev + 2.0 ? 1 : 0)
                rawTempoEvents.append(IOSRawTempoEvent(
                    beat: dirBeat, bpm: currentBpm, gradual: abs(currentBpm - prev) >= 4.0 && dirBeat > 0.1,
                    symbol: dirBeat <= 0.1 ? "tempo" : (tr < 0 ? "rit." : (tr > 0 ? "accel." : "a tempo")),
                    labelVi: dirBeat <= 0.1 ? "Đều nhịp" : (tr < 0 ? "Chậm dần" : (tr > 0 ? "Nhanh dần" : "Đúng nhịp")),
                    trend: dirBeat <= 0.1 ? 0 : tr
                ))
            }
            inDirection = false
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
        case "voice": if inNote, let v = Int(val) { nVoice = v; nVoiceExplicit = true }
        case "note": finishNote(); inNote = false
        case "measure":
            let endB = mStartBeat + (maxBeatsInMeasure > 0 ? maxBeatsInMeasure : expectedM)
            rawMeasures.append(IOSRawMeasureDef(num: currentMeasureNum, startBeat: mStartBeat, endBeat: endB, targetBpm: currentBpm, page: 1, x: 0, y: 0, w: 0, h: 0))
            beatCursor = endB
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
        rawNotes.append(IOSRawScoreNote(
            measure: currentMeasureNum, beat: mStartBeat + onsetLocal, durBeats: durB,
            midi: UInt8(midiInt), isRh: nStaff == 1, voice: nVoiceExplicit ? nVoice : nStaff,
            targetBpm: currentBpm, accent: nAccent, tenuto: nTenuto, staccato: nStaccato,
            fermata: nFermata, inSlur: slurDepth > 0, arpeggio: nArpeggio, grace: nGrace,
            tieStart: nTieStart, tieStop: nTieStop
        ))
    }

    private func compile(id: String, title: String, composer: String, keyAndMeter: String, layout: ScoreLayoutDoc?, pagePaths: [String], sections: [ScoreSectionDef]) -> CompiledPianoScore {
        if let ws = activeWedgeStart {
            rawWedges.append(IOSWedgeSpan(startBeat: ws, endBeat: max(ws + 0.5, beatCursor), deltaVel: activeWedgeDelta))
            activeWedgeStart = nil
        }
        let withLayout = rawMeasures.map { m -> IOSRawMeasureDef in
            let box = layout?.measures?["\(m.num)"]
            return IOSRawMeasureDef(num: m.num, startBeat: m.startBeat, endBeat: m.endBeat, targetBpm: m.targetBpm, page: box?.page ?? 1, x: box?.x ?? 0, y: box?.y ?? 0, w: box?.w ?? 0, h: box?.h ?? 0)
        }
        return IOSPianoHumanizer.compileExpressive(
            id: id, title: title, composer: composer, keyAndMeter: keyAndMeter,
            baseBpm: baseBpm > 0 ? baseBpm : 65.0, rawNotes: rawNotes, wedges: rawWedges,
            dynEvents: rawDynEvents, tempoEvents: rawTempoEvents, rawMeasures: withLayout,
            rawPedals: rawPedals, engravedPages: pagePaths, sections: sections
        )
    }

    static func fromSimpleExercise(_ ex: PianoExerciseSpec) -> CompiledPianoScore {
        IOSPianoHumanizer.humanizeSimpleExercise(ex)
    }
}
