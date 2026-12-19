import AVFoundation
import Foundation

/// Dedicated Singleton iPadOS / iOS Audio Engine:
/// 1. Forces `AVAudioSession` `.playback` category so English speech & Piano notes ALWAYS play through iPad speakers
///    even when iPad Silent Mode / Control Center Mute Bell is turned ON!
/// 2. Persists `AVSpeechSynthesizer` strongly for app lifetime (never deallocated by SwiftUI struct rebuilds)
///    and selects a verified installed English voice.
/// 3. Synthesizes real multi-harmonic 16-bit PCM WAV Acoustic Piano notes in memory via `AVAudioPlayer`.
@MainActor
final class MobileAudioEngine: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = MobileAudioEngine()

    @Published var speechRate: Float = 0.48 // 0.38=Slow, 0.48=Standard, 0.56=Fast
    @Published var isSpeaking: Bool = false

    private let synthesizer = AVSpeechSynthesizer()
    private var pianoPlayer: AVAudioPlayer?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    private func activatePlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true, options: [])
        } catch {
            try? session.setCategory(.playback)
            try? session.setActive(true)
        }
    }

    private func resolveBestEnglishVoice() -> AVSpeechSynthesisVoice? {
        let installed = AVSpeechSynthesisVoice.speechVoices()
        if let gb = installed.first(where: { $0.language == "en-GB" }) { return gb }
        if let us = installed.first(where: { $0.language == "en-US" }) { return us }
        if let anyEn = installed.first(where: { $0.language.lowercased().hasPrefix("en") }) { return anyEn }
        return AVSpeechSynthesisVoice(language: "en-US") ?? AVSpeechSynthesisVoice(language: "en-GB")
    }

    func speakEnglish(_ text: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        activatePlaybackSession()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = resolveBestEnglishVoice()
        utterance.rate = speechRate
        utterance.volume = 1.0
        utterance.pitchMultiplier = 1.0
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stopAudio() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        pianoPlayer?.stop()
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    // =========================================================================
    // ACOUSTIC PIANO HARMONIC WAV SYNTHESIZER (iPHONE & iPAD)
    // =========================================================================
    func playPianoNotes(_ rawTokens: [String], noteMs: Int = 380) {
        guard !rawTokens.isEmpty else { return }
        activatePlaybackSession()

        let sampleRate = 22050
        let samplesPerNote = (sampleRate * noteMs) / 1000
        var pcm = [Int16](repeating: 0, count: samplesPerNote * rawTokens.count)

        for (nIdx, token) in rawTokens.enumerated() {
            let freq = Self.frequencyHz(for: Self.normalizeNote(token))
            let baseOffset = nIdx * samplesPerNote
            for i in 0..<samplesPerNote {
                let t = Double(i) / Double(sampleRate)
                let env = exp(-4.0 * t) * min(1.0, Double(i) / 120.0)
                let wave = 0.62 * sin(2.0 * .pi * freq * t)
                         + 0.26 * sin(4.0 * .pi * freq * t)
                         + 0.12 * sin(6.0 * .pi * freq * t)
                pcm[baseOffset + i] = Int16(max(-32000.0, min(32000.0, wave * env * 23000.0)))
            }
        }

        let wavData = Self.encodeWav16Mono(pcm: pcm, sampleRate: sampleRate)
        if let player = try? AVAudioPlayer(data: wavData) {
            player.volume = 1.0
            player.prepareToPlay()
            player.play()
            pianoPlayer = player
        }
    }

    static func normalizeNote(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        s = s.replacingOccurrences(of: "DB", with: "C#")
             .replacingOccurrences(of: "EB", with: "D#")
             .replacingOccurrences(of: "GB", with: "F#")
             .replacingOccurrences(of: "AB", with: "G#")
             .replacingOccurrences(of: "BB", with: "A#")
        if s.hasSuffix("3") || s.hasSuffix("2") {
            s = String(s.dropLast()) + "4"
        }
        return s
    }

    private static func frequencyHz(for note: String) -> Double {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        guard note.count >= 2, let octChar = note.last, let oct = Int(String(octChar)) else { return 261.63 }
        let pitch = String(note.dropLast())
        guard let semi = names.firstIndex(of: pitch) else { return 261.63 }
        let midi = (oct + 1) * 12 + semi
        return 440.0 * pow(2.0, Double(midi - 69) / 12.0)
    }

    private static func encodeWav16Mono(pcm: [Int16], sampleRate: Int) -> Data {
        let dataBytes = pcm.count * 2
        var d = Data(capacity: 44 + dataBytes)
        d.append(contentsOf: Array("RIFF".utf8))
        d.append(uint32LE(UInt32(36 + dataBytes)))
        d.append(contentsOf: Array("WAVEfmt ".utf8))
        d.append(uint32LE(16))
        d.append(uint16LE(1))
        d.append(uint16LE(1))
        d.append(uint32LE(UInt32(sampleRate)))
        d.append(uint32LE(UInt32(sampleRate * 2)))
        d.append(uint16LE(2))
        d.append(uint16LE(16))
        d.append(contentsOf: Array("data".utf8))
        d.append(uint32LE(UInt32(dataBytes)))
        pcm.withUnsafeBytes { rawBuf in
            d.append(contentsOf: rawBuf)
        }
        return d
    }

    private static func uint16LE(_ v: UInt16) -> Data { var le = v.littleEndian; return Data(bytes: &le, count: 2) }
    private static func uint32LE(_ v: UInt32) -> Data { var le = v.littleEndian; return Data(bytes: &le, count: 4) }
}
