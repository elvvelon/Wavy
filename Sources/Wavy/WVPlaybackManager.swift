//
//  WVPlaybackManager.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import AVFoundation
import Foundation
import Observation

/// An observable audio player for a single audio file, designed to drive SwiftUI views.
///
/// `WVPlaybackManager` wraps `AVPlayer` and publishes playback state
/// (``isPlaying``, ``currentTime``, ``duration``, ``playbackProgress``) through the
/// Observation framework, so any SwiftUI view that reads these properties updates automatically.
///
/// Only one manager plays at a time across the whole app: calling ``resume()`` on one manager
/// automatically stops any other manager that is currently playing.
///
/// Use it directly when you want to build your own player UI, for example together with
/// ``WVWaveformSlider``:
///
/// ```swift
/// struct CustomPlayer: View {
///     let url: URL
///     @State private var manager = WVPlaybackManager()
///
///     var body: some View {
///         HStack {
///             Button(manager.isPlaying ? "Pause" : "Play") {
///                 manager.togglePlayback(for: url)
///             }
///             WVWaveformSlider(
///                 amplitudes: [],
///                 progress: Binding(
///                     get: { manager.playbackProgress },
///                     set: { manager.seek(to: $0) }
///                 )
///             )
///         }
///         .task { manager.load(url: url) }
///     }
/// }
/// ```
///
/// - Note: The class is `final` and isolated to the main actor. Customize behavior by
///   composition (wrapping the manager or observing its state) rather than subclassing.
@Observable
@MainActor
public final class WVPlaybackManager {
    /// Whether audio is currently playing.
    public private(set) var isPlaying: Bool = false

    /// The current playback position, in seconds.
    public private(set) var currentTime: TimeInterval = 0.0

    /// The total duration of the loaded audio, in seconds.
    ///
    /// The value is `0` until the asset duration has been loaded asynchronously after ``load(url:)``.
    public private(set) var duration: TimeInterval = 0.0

    /// The playback position as a fraction of ``duration`` in the range `0...1`.
    public private(set) var playbackProgress: Double = 0.0

    /// The URL of the currently loaded audio file, or `nil` if nothing has been loaded yet.
    public private(set) var currentURL: URL?

    /// Whether the manager configures the shared `AVAudioSession` for playback before playing.
    ///
    /// When `true` (the default), the manager sets the `.playback` category and activates the
    /// session on iOS right before playback starts. Set it to `false` if your app manages the
    /// audio session itself. This property has no effect on macOS.
    public var configuresAudioSession: Bool

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var timeObserverToken: Any?
    @ObservationIgnored private var endObserverToken: (any NSObjectProtocol)?

    /// Creates an empty playback manager.
    ///
    /// Call ``load(url:)`` or ``togglePlayback(for:)`` to start working with an audio file.
    ///
    /// - Parameter configuresAudioSession: Whether the manager should configure the shared
    ///   audio session for playback. Defaults to `true`. See ``configuresAudioSession``.
    public init(configuresAudioSession: Bool = true) {
        self.configuresAudioSession = configuresAudioSession
    }

    isolated deinit {
        if let token = timeObserverToken {
            player?.removeTimeObserver(token)
        }
        if let token = endObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    // MARK: - API

    /// Loads an audio file and prepares it for playback.
    ///
    /// Loading a new URL stops the current playback and resets the position to the beginning.
    /// Loading the URL that is already loaded does nothing. The ``duration`` is loaded
    /// asynchronously and becomes available shortly after this call.
    ///
    /// - Parameter url: A local file URL or a remote URL supported by `AVPlayer`.
    public func load(url: URL) {
        guard currentURL != url else { return }
        stop()

        currentURL = url
        duration = 0.0
        let playerItem = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: playerItem)

        Task { [weak self] in
            guard let assetDuration = try? await playerItem.asset.load(.duration) else { return }
            guard let self, self.currentURL == url else { return }
            let seconds = CMTimeGetSeconds(assetDuration)
            if seconds.isFinite {
                self.duration = seconds
            }
        }

        setupObservers(for: playerItem)
    }

    /// Toggles between playing and paused for the given URL.
    ///
    /// If `url` differs from ``currentURL``, the file is loaded first and playback starts.
    ///
    /// - Parameter url: The audio file to play or pause.
    public func togglePlayback(for url: URL) {
        if currentURL != url {
            load(url: url)
        }

        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    /// Starts or resumes playback of the loaded file.
    ///
    /// Any other `WVPlaybackManager` that is currently playing is stopped. If playback had
    /// reached the end, it restarts from the beginning. Does nothing if no file is loaded.
    public func resume() {
        guard let player else { return }
        WVPlaybackCoordinator.shared.willStartPlayback(for: self)
        activateAudioSessionIfNeeded()

        if playbackProgress >= 1.0 {
            seek(to: 0.0)
        }

        player.play()
        isPlaying = true
    }

    /// Pauses playback, keeping the current position.
    public func pause() {
        player?.pause()
        isPlaying = false
        WVPlaybackCoordinator.shared.didStopPlayback(for: self)
    }

    /// Stops playback and rewinds to the beginning.
    public func stop() {
        player?.pause()
        isPlaying = false
        seek(to: 0.0)
        WVPlaybackCoordinator.shared.didStopPlayback(for: self)
    }

    /// Moves the playback position to the given fraction of the duration.
    ///
    /// - Parameter progress: The target position in the range `0...1`. Values outside the
    ///   range are clamped.
    public func seek(to progress: Double) {
        let clamped = progress.isFinite ? max(0.0, min(progress, 1.0)) : 0.0
        playbackProgress = clamped
        currentTime = duration * clamped

        guard let player, duration > 0 else { return }
        let targetTime = CMTime(seconds: currentTime, preferredTimescale: 600)
        player.seek(to: targetTime, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    // MARK: - Private Observers

    private func setupObservers(for item: AVPlayerItem) {
        if let token = timeObserverToken {
            player?.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let token = endObserverToken {
            NotificationCenter.default.removeObserver(token)
            endObserverToken = nil
        }

        let interval = CMTime(seconds: 0.033, preferredTimescale: 600)
        timeObserverToken = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self, self.isPlaying else { return }
                let current = CMTimeGetSeconds(time)
                if current.isFinite {
                    self.currentTime = current
                    if self.duration > 0 {
                        self.playbackProgress = min(max(current / self.duration, 0.0), 1.0)
                    }
                }
            }
        }

        endObserverToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.isPlaying = false
                self.playbackProgress = 1.0
                self.currentTime = self.duration
                WVPlaybackCoordinator.shared.didStopPlayback(for: self)
            }
        }
    }

    private func activateAudioSessionIfNeeded() {
        #if os(iOS)
        guard configuresAudioSession else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }
}
