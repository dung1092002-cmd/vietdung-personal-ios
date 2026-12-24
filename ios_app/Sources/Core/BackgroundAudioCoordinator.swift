import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(MediaPlayer)
import MediaPlayer
#endif

/// Central background audio session, interruption handling, and Lock Screen / Earbud controls (iOS/iPadOS).
@MainActor
final class BackgroundAudioCoordinator: ObservableObject {
    static let shared = BackgroundAudioCoordinator()
    static let mixStorageKey = "vd2.audio.mixWithOthers"

    @Published var mixWithOtherApps: Bool {
        didSet {
            UserDefaults.standard.set(mixWithOtherApps, forKey: Self.mixStorageKey)
            configurePlaybackSession(spoken: lastSpokenMode)
        }
    }

    private var commandsConfigured = false
    private var lastSpokenMode = false
    private var onPlay: (() -> Void)?
    private var onPause: (() -> Void)?
    private var onToggle: (() -> Void)?
    private var onSeek: ((Double) -> Void)?
    private var lastDuration: Double = 0
    private var lastElapsed: Double = 0
    private var observers: [NSObjectProtocol] = []

    private init() {
        mixWithOtherApps = UserDefaults.standard.bool(forKey: Self.mixStorageKey)
        setupNotifications()
        setupRemoteCommandsIfNeeded()
    }

    func configurePlaybackSession(spoken: Bool = false) {
        lastSpokenMode = spoken
        #if canImport(AVFoundation) && !os(macOS)
        let session = AVAudioSession.sharedInstance()
        let opts: AVAudioSession.CategoryOptions = mixWithOtherApps ? [.mixWithOthers] : []
        let mode: AVAudioSession.Mode = spoken ? .spokenAudio : .default
        try? session.setCategory(.playback, mode: mode, options: opts)
        try? session.setPreferredSampleRate(44_100.0)
        try? session.setActive(true)
        #endif
    }

    func bindActiveControls(
        onPlay: @escaping () -> Void,
        onPause: @escaping () -> Void,
        onToggle: @escaping () -> Void,
        onSeek: ((Double) -> Void)? = nil
    ) {
        self.onPlay = onPlay
        self.onPause = onPause
        self.onToggle = onToggle
        self.onSeek = onSeek
        setupRemoteCommandsIfNeeded()
    }

    func publishNowPlaying(title: String, subtitle: String, duration: Double, elapsed: Double, isPlaying: Bool) {
        lastDuration = max(0, duration)
        lastElapsed = max(0, elapsed)
        #if canImport(MediaPlayer)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: subtitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: lastElapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if lastDuration > 0 { info[MPMediaItemPropertyPlaybackDuration] = lastDuration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        #endif
    }

    func updateNowPlayingTime(elapsed: Double, isPlaying: Bool) {
        lastElapsed = max(0, elapsed)
        #if canImport(MediaPlayer)
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = lastElapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        #endif
    }

    func clearNowPlaying() {
        #if canImport(MediaPlayer)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        #endif
    }

    private func setupNotifications() {
        #if canImport(AVFoundation) && !os(macOS)
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            Task { @MainActor in
                guard let self else { return }
                if type == .began {
                    self.onPause?()
                } else if type == .ended,
                          let optRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
                          AVAudioSession.InterruptionOptions(rawValue: optRaw).contains(.shouldResume) {
                    self.configurePlaybackSession(spoken: self.lastSpokenMode)
                    self.onPlay?()
                }
            }
        })
        observers.append(nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            guard let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw),
                  reason == .oldDeviceUnavailable else { return }
            Task { @MainActor in self?.onPause?() }
        })
        #endif
    }

    private func setupRemoteCommandsIfNeeded() {
        guard !commandsConfigured else { return }
        commandsConfigured = true
        #if canImport(MediaPlayer)
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.isEnabled = true
        cc.playCommand.addTarget { [weak self] _ in
            guard let play = self?.onPlay else { return .noActionableNowPlayingItem }
            Task { @MainActor in play() }
            return .success
        }
        cc.pauseCommand.isEnabled = true
        cc.pauseCommand.addTarget { [weak self] _ in
            guard let pause = self?.onPause else { return .noActionableNowPlayingItem }
            Task { @MainActor in pause() }
            return .success
        }
        cc.togglePlayPauseCommand.isEnabled = true
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let toggle = self?.onToggle else { return .noActionableNowPlayingItem }
            Task { @MainActor in toggle() }
            return .success
        }
        cc.stopCommand.isEnabled = true
        cc.stopCommand.addTarget { [weak self] _ in
            guard let pause = self?.onPause else { return .noActionableNowPlayingItem }
            Task { @MainActor in pause() }
            return .success
        }
        cc.changePlaybackPositionCommand.isEnabled = true
        cc.changePlaybackPositionCommand.addTarget { [weak self] ev in
            guard let posEv = ev as? MPChangePlaybackPositionCommandEvent,
                  let seek = self?.onSeek else { return .commandFailed }
            Task { @MainActor in seek(posEv.positionTime) }
            return .success
        }
        cc.skipForwardCommand.isEnabled = true
        cc.skipForwardCommand.preferredIntervals = [10]
        cc.skipForwardCommand.addTarget { [weak self] _ in
            guard let self, let seek = self.onSeek else { return .commandFailed }
            let target = self.lastDuration > 0 ? min(self.lastDuration, self.lastElapsed + 10) : self.lastElapsed + 10
            Task { @MainActor in seek(target) }
            return .success
        }
        cc.skipBackwardCommand.isEnabled = true
        cc.skipBackwardCommand.preferredIntervals = [10]
        cc.skipBackwardCommand.addTarget { [weak self] _ in
            guard let self, let seek = self.onSeek else { return .commandFailed }
            let target = max(0, self.lastElapsed - 10)
            Task { @MainActor in seek(target) }
            return .success
        }
        #endif
    }
}
