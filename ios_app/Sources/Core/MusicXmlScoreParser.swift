import Foundation

private struct ScoreLayoutDoc: Decodable { let pages: [String]?; let measures: [String: ScoreLayoutBox]? }
private struct ScoreLayoutBox: Decodable { let page: Int; let x: Double; let y: Double; let w: Double; let h: Double }

/// 1:1 Swift port of PC MusicXmlScoreParser.cs with Repeat/Volta unrolling, Ornaments, Pickup M0, and Urtext mode.
final class MusicXmlScoreParser: NSObject, XMLParserDelegate {
    private static let stepSemi: [String: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
    private static let dynVel: [String: Int] = ["ppp": 26, "pp": 36, "p": 50, "mp": 65, "mf": 80, "f": 98, "ff": 114, "fff": 124]

    private var divisions: Double = 8; private var beatsPerMeasure: Int = 4; private var beatType: Int = 4
    private var currentFifths: Int = 0; private var currentBpm: Double = 65; private var baseBpm: Double = 0
    private var currentMeasureNum: Int = 0; private var posBeats: Double = 0; private var lastOnsetBeats: Double = 0; private var maxBeatsInMeasure: Double = 0
    private var slurDepth: Int = 0; private var activeWedgeStartLocal: Double? = nil; private var activeWedgeMeasureIdx: Int = 0; private var activeWedgeDelta: Int = 0

    private var inNote = false; private var inBackup = false; private var inForward = false
    private var inAttributes = false; private var inDirection = false; private var inDynamics = false
    private var dirExplicitTp: Double? = nil; private var dirWords: [String] = []; private var dirAddedWedge = false
    private var textBuf = ""
    private var nGrace = false; private var nChord = false; private var nHasPitch = false
    private var nStep = "C"; private var nAlter = 0; private var nOct = 4; private var nDur: Double = 0
    private var nStaff = 1; private var nVoice = 1; private var nVoiceExplicit = false
    private var nTieStart = false; private var nTieStop = false
    private var nAccent = false; private var nTenuto = false; private var nStaccato = false
    private var nFermata = false; private var nArpeggio = false
    private var nTrill = false; private var nMordent = false; private var nInvMordent = false
    private var backupDur: Double = 0

    private var mForwardRepeat = false; private var mBackwardRepeat = false
    private var mEndings: Set<Int> = []; private var mStopsEnding = false
    private var mNotes: [IOSRawScoreNote] = []; private var mWedges: [IOSWedgeSpan] = []
    private var mDyn: [IOSRawDynEvent] = []; private var mTempo: [IOSRawTempoEvent] = []
    private var mPedals: [(beat: Double, down: Bool)] = []
    private var parsedMeasures: [IOSParsedXmlMeasure] = []

    static func resolveBundleUrl(name: String, ext: String, subdirs: [String?]) -> URL? {
        subdirs.lazy.compactMap { Bundle.main.url(forResource: name, withExtension: ext, subdirectory: $0) }.first
    }

    static func loadFromBundle(id: String, title: String, composer: String, keyAndMeter: String, prefix: String, sections: [ScoreSectionDef], urtextMode: Bool = false, printedBpm: Double? = nil) -> CompiledPianoScore? {
        guard let xmlUrl = resolveBundleUrl(name: prefix, ext: "musicxml", subdirs: ["Scores", nil]), let data = try? Data(contentsOf: xmlUrl) else { return nil }
        let parser = MusicXmlScoreParser(); let xp = XMLParser(data: data); xp.delegate = parser
        guard xp.parse(), !parser.parsedMeasures.isEmpty else { return nil }
        var layout: ScoreLayoutDoc? = nil
        if let layUrl = resolveBundleUrl(name: "\(prefix).layout", ext: "json", subdirs: ["Scores/Engraved", "Engraved", nil]), let layData = try? Data(contentsOf: layUrl) {
            layout = try? JSONDecoder().decode(ScoreLayoutDoc.self, from: layData)
        }
        return parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: layout, pagePaths: layout?.pages ?? [], sections: sections, urtextMode: urtextMode, printedBpm: printedBpm)
    }

    static func loadFromData(_ data: Data, id: String, title: String, composer: String, keyAndMeter: String, pagePaths: [String] = [], sections: [ScoreSectionDef] = [], urtextMode: Bool = false, printedBpm: Double? = nil) -> CompiledPianoScore? {
        let parser = MusicXmlScoreParser(); let xp = XMLParser(data: data); xp.delegate = parser
        guard xp.parse(), !parser.parsedMeasures.isEmpty else { return nil }
        let totalPrinted = parser.parsedMeasures.count
        let autoSections: [ScoreSectionDef] = sections.isEmpty ? stride(from: 1, through: totalPrinted, by: 16).enumerated().map { idx, s in
            let e = min(totalPrinted, s + 15); let bpm = max(40, Int((parser.baseBpm > 0 ? parser.baseBpm : 65).rounded()))
            return ScoreSectionDef(id: "AUTO_\(idx + 1)", title: "Đoạn \(idx + 1)", rangeLabel: "Ô \(s)–\(e)", startMeasure: s, endMeasure: e, practiceBpm: bpm, guideTip: "Chia tự động mỗi ~16 ô nhịp để luyện chắc tay.")
        } : sections
        return parser.compile(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, layout: nil, pagePaths: pagePaths, sections: autoSections, urtextMode: urtextMode, printedBpm: printedBpm)
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName qName: String?, attributes attrs: [String: String]) {
        textBuf = ""
        let localBeat = posBeats
        switch name {
        case "measure":
            currentMeasureNum = Int(attrs["number"] ?? "") ?? (parsedMeasures.count + 1)
            posBeats = 0; lastOnsetBeats = 0; maxBeatsInMeasure = 0
            mForwardRepeat = false; mBackwardRepeat = false; mEndings.removeAll(); mStopsEnding = false
            mNotes.removeAll(keepingCapacity: true); mWedges.removeAll(keepingCapacity: true)
            mDyn.removeAll(keepingCapacity: true); mTempo.removeAll(keepingCapacity: true); mPedals.removeAll(keepingCapacity: true)
        case "attributes": inAttributes = true
        case "direction":
            inDirection = true; dirExplicitTp = nil; dirWords.removeAll(keepingCapacity: true); dirAddedWedge = false
        case "backup": inBackup = true; backupDur = 0
        case "forward": inForward = true; backupDur = 0
        case "dynamics": inDynamics = true
        case "repeat":
            let dir = attrs["direction"] ?? ""
            if dir == "forward" { mForwardRepeat = true }
            else if dir == "backward" { mBackwardRepeat = true }
        case "ending":
            let numStr = attrs["number"] ?? ""
            for tok in numStr.split(whereSeparator: { $0 == "," || $0 == " " }) {
                if let v = Int(tok) { mEndings.insert(v) }
            }
            let et = attrs["type"] ?? ""
            if et == "stop" || et == "discontinue" { mStopsEnding = true }
        case "sound":
            if let tStr = attrs["tempo"], let tp = Double(tStr), tp > 20 {
                if baseBpm <= 0 { baseBpm = tp }
                if inDirection { dirExplicitTp = tp }
                else {
                    let tr = tp < currentBpm - 2 ? -1 : (tp > currentBpm + 2 ? 1 : 0)
                    currentBpm = tp
                    mTempo.append(IOSRawTempoEvent(beat: localBeat, bpm: tp, gradual: tr < 0 && (!parsedMeasures.isEmpty || localBeat > 0.1), symbol: tr < 0 ? "rit." : (tr > 0 ? "accel." : "tempo"), labelVi: tr < 0 ? "Chậm dần" : (tr > 0 ? "Nhanh dần" : "Đúng nhịp"), trend: tr))
                }
            }
        case "wedge":
            if !dirAddedWedge {
                let wt = attrs["type"] ?? ""
                if wt == "crescendo" { activeWedgeStartLocal = localBeat; activeWedgeMeasureIdx = parsedMeasures.count; activeWedgeDelta = 18 }
                else if wt == "diminuendo" { activeWedgeStartLocal = localBeat; activeWedgeMeasureIdx = parsedMeasures.count; activeWedgeDelta = -16 }
                else if wt == "stop", let ws = activeWedgeStartLocal {
                    if activeWedgeMeasureIdx == parsedMeasures.count {
                        mWedges.append(IOSWedgeSpan(startBeat: ws, endBeat: max(ws + 0.5, localBeat), deltaVel: activeWedgeDelta))
                    } else {
                        var span = localBeat - ws
                        for k in activeWedgeMeasureIdx..<parsedMeasures.count { span += parsedMeasures[k].beatsDuration }
                        parsedMeasures[activeWedgeMeasureIdx].wedges.append(IOSWedgeSpan(startBeat: ws, endBeat: ws + max(0.5, span), deltaVel: activeWedgeDelta))
                    }
                    activeWedgeStartLocal = nil
                }
            }
        case "pedal":
            let pt = attrs["type"] ?? ""
            if pt == "start" { mPedals.append((localBeat, true)) }
            else if pt == "stop" { mPedals.append((localBeat, false)) }
            else if pt == "change" { mPedals.append((localBeat, false)); mPedals.append((localBeat, true)) }
        case "note":
            inNote = true; nGrace = false; nChord = false; nHasPitch = false
            nStep = "C"; nAlter = 0; nOct = 4; nDur = 0; nStaff = 1; nVoice = 1; nVoiceExplicit = false
            nTieStart = false; nTieStop = false; nAccent = false; nTenuto = false
            nStaccato = false; nFermata = false; nArpeggio = false
            nTrill = false; nMordent = false; nInvMordent = false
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
        case "trill-mark": if inNote { nTrill = true }
        case "mordent": if inNote { nMordent = true }
        case "inverted-mordent": if inNote { nInvMordent = true }
        default:
            if inDynamics, let dv = Self.dynVel[name] {
                mDyn.append(IOSRawDynEvent(beat: localBeat, vel: dv, symbol: name))
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { textBuf += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let val = textBuf.trimmingCharacters(in: .whitespacesAndNewlines)
        let localBeat = posBeats
        let expectedM = Double(beatsPerMeasure) * (4.0 / Double(max(1, beatType)))
        let isStartOfPiece = parsedMeasures.isEmpty && localBeat <= 0.1
        switch name {
        case "divisions": if inAttributes, let d = Double(val), d > 0 { divisions = d }
        case "fifths": if inAttributes, let f = Int(val) { currentFifths = min(7, max(-7, f)) }
        case "beats": if inAttributes, let b = Int(val), b > 0 { beatsPerMeasure = b }
        case "beat-type": if inAttributes, let bt = Int(val), bt > 0 { beatType = bt }
        case "attributes": inAttributes = false
        case "dynamics": inDynamics = false
        case "words": if inDirection && !val.isEmpty { dirWords.append(val.lowercased()) }
        case "direction":
            IOSMusicXmlRepeatAndOrnamentHelper.parseDirectionTempoAndWedges(
                words: dirWords, explicitTp: dirExplicitTp, localBeat: localBeat, expectedM: expectedM,
                isStartOfPiece: isStartOfPiece, baseBpm: baseBpm, currentBpm: &currentBpm,
                hasOpenWedge: activeWedgeStartLocal != nil, dirAddedWedge: &dirAddedWedge,
                mTempo: &mTempo, mWedges: &mWedges
            )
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
            let mBeats = maxBeatsInMeasure > 0 ? maxBeatsInMeasure : expectedM
            parsedMeasures.append(IOSParsedXmlMeasure(num: currentMeasureNum, beatsDuration: mBeats, endBpm: currentBpm, endFifths: currentFifths, hasForwardRepeat: mForwardRepeat, hasBackwardRepeat: mBackwardRepeat, endingNumbers: mEndings, stopsEnding: mStopsEnding, notes: mNotes, wedges: mWedges, dynEvents: mDyn, tempoEvents: mTempo, pedals: mPedals))
        default: break
        }
    }

    private func finishNote() {
        let durB = nGrace ? 0.12 : nDur
        let onsetLocal = nChord ? lastOnsetBeats : posBeats
        if !nChord && !nGrace { lastOnsetBeats = posBeats; posBeats += durB; if posBeats > maxBeatsInMeasure { maxBeatsInMeasure = posBeats } }
        guard nHasPitch else { return }
        let midiInt = (nOct + 1) * 12 + (Self.stepSemi[nStep] ?? 0) + nAlter
        guard (21...108).contains(midiInt) else { return }
        let baseNote = IOSRawScoreNote(measure: currentMeasureNum, beat: onsetLocal, durBeats: durB, midi: UInt8(midiInt), isRh: nStaff == 1, voice: nVoiceExplicit ? nVoice : nStaff, targetBpm: currentBpm, accent: nAccent, tenuto: nTenuto, staccato: nStaccato, fermata: nFermata, inSlur: slurDepth > 0, arpeggio: nArpeggio, grace: nGrace, tieStart: nTieStart, tieStop: nTieStop)
        mNotes.append(contentsOf: IOSMusicXmlRepeatAndOrnamentHelper.synthesizeOrnamentNotes(base: baseNote, fifths: currentFifths, hasTrill: nTrill, hasMordent: nMordent, hasInvMordent: nInvMordent))
    }

    private func compile(id: String, title: String, composer: String, keyAndMeter: String, layout: ScoreLayoutDoc?, pagePaths: [String], sections: [ScoreSectionDef], urtextMode: Bool, printedBpm: Double?) -> CompiledPianoScore {
        if let ws = activeWedgeStartLocal, activeWedgeMeasureIdx < parsedMeasures.count {
            var span = -ws
            for k in activeWedgeMeasureIdx..<parsedMeasures.count { span += parsedMeasures[k].beatsDuration }
            parsedMeasures[activeWedgeMeasureIdx].wedges.append(IOSWedgeSpan(startBeat: ws, endBeat: ws + max(0.5, span), deltaVel: activeWedgeDelta))
            activeWedgeStartLocal = nil
        }
        let unrolled = IOSMusicXmlRepeatAndOrnamentHelper.unroll(measures: parsedMeasures)
        let withLayout = unrolled.rawMeasures.map { m -> IOSRawMeasureDef in
            let box = layout?.measures?["\(m.num)"]
            return IOSRawMeasureDef(num: m.num, startBeat: m.startBeat, endBeat: m.endBeat, targetBpm: m.targetBpm, page: box?.page ?? 1, x: box?.x ?? 0, y: box?.y ?? 0, w: box?.w ?? 0, h: box?.h ?? 0)
        }
        return IOSPianoHumanizer.compileExpressive(id: id, title: title, composer: composer, keyAndMeter: keyAndMeter, baseBpm: baseBpm > 0 ? baseBpm : 65.0, rawNotes: unrolled.notes, wedges: unrolled.wedges, dynEvents: unrolled.dyn, tempoEvents: unrolled.tempo, rawMeasures: withLayout, rawPedals: unrolled.pedals, engravedPages: pagePaths, sections: sections, urtextMode: urtextMode, printedBpm: printedBpm, distinctMeasureCount: parsedMeasures.count)
    }

    static func fromSimpleExercise(_ ex: PianoExerciseSpec) -> CompiledPianoScore { IOSPianoHumanizer.humanizeSimpleExercise(ex) }
}
