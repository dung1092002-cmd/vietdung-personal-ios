import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Appllama Native Law #10 & #11: Haptics as Punctuation & Silent-Switch Audio Hygiene.
enum AppllamaHaptics {
    static func selection() {
        #if canImport(UIKit)
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
        #endif
    }

    static func lightImpact() {
        #if canImport(UIKit)
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
        #endif
    }

    static func mediumImpact() {
        #if canImport(UIKit)
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        #endif
    }

    static func success() {
        #if canImport(UIKit)
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        #endif
    }

    static func warning() {
        #if canImport(UIKit)
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.warning)
        #endif
    }
}

/// Explicit User-Initiated Pronunciation TTS Engine (Cambridge en-GB / en-US).
@MainActor
final class AppllamaSpeechService: ObservableObject {
    static let shared = AppllamaSpeechService()
    @Published private(set) var isSpeaking: Bool = false

    #if canImport(AVFoundation)
    private let synthesizer = AVSpeechSynthesizer()
    #endif

    func speakEnglish(_ text: String, rate: Float = 0.48, lang: String = "en-GB") {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        #if canImport(AVFoundation)
        #if !os(macOS)
        BackgroundAudioCoordinator.shared.configurePlaybackSession(spoken: true)
        BackgroundAudioCoordinator.shared.publishNowPlaying(
            title: "Đọc phát âm Tiếng Anh", subtitle: "Việt Dũng • \(lang == "en-US" ? "US" : "UK") TTS",
            duration: 0, elapsed: 0, isPlaying: true
        )
        #endif
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        let fallbackLang = lang == "en-US" ? "en-GB" : "en-US"
        utterance.voice = AVSpeechSynthesisVoice(language: lang) ?? AVSpeechSynthesisVoice(language: fallbackLang)
        utterance.rate = rate
        isSpeaking = true
        synthesizer.speak(utterance)
        isSpeaking = false
        #endif
    }

    func speakUk(_ text: String, rate: Float = 0.48) { speakEnglish(text, rate: rate, lang: "en-GB") }
    func speakUs(_ text: String, rate: Float = 0.48) { speakEnglish(text, rate: rate, lang: "en-US") }

    func stop() {
        #if canImport(AVFoundation)
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        #endif
    }
}
