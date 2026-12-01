//
//  WVAudioPlayerView.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import SwiftUI

/// A compact, ready-to-use audio player with a play/pause button, a scrubbable waveform
/// and a time label — similar to voice messages in messengers.
///
/// Drop it into any SwiftUI hierarchy with just a URL:
///
/// ```swift
/// WVAudioPlayerView(audioURL: recordingURL, tintColor: .orange)
/// ```
///
/// The view owns its own ``WVPlaybackManager`` and computes the waveform with
/// ``WVWaveformAnalyzer`` when it appears. Only one player plays at a time: starting one
/// automatically stops the others.
///
/// If the parent needs to know which file is playing (for example, to highlight a row in a list),
/// pass a binding to ``init(audioURL:activePlayingURL:tintColor:barCount:)``:
///
/// ```swift
/// @State private var playingURL: URL?
///
/// var body: some View {
///     List(recordings, id: \.self) { url in
///         WVAudioPlayerView(audioURL: url, activePlayingURL: $playingURL)
///             .listRowBackground(url == playingURL ? Color.yellow.opacity(0.1) : nil)
///     }
/// }
/// ```
///
/// Playback stops automatically when the view disappears.
public struct WVAudioPlayerView: View {
    let audioURL: URL
    let tintColor: Color
    let barCount: Int
    @Binding var activePlayingURL: URL?

    @State private var audioManager = WVPlaybackManager()
    @State private var amplitudes: [Float] = []
    @State private var isLoadingAmplitudes = true

    /// Creates a player for an audio file.
    ///
    /// - Parameters:
    ///   - audioURL: A local file URL of the audio to play. The waveform is only available for
    ///     local files; remote URLs play with a placeholder waveform.
    ///   - tintColor: The accent color of the button and the waveform. Defaults to the app accent color.
    ///   - barCount: The number of waveform bars. Defaults to `36`.
    public init(
        audioURL: URL,
        tintColor: Color = .accentColor,
        barCount: Int = 36
    ) {
        self.init(audioURL: audioURL, activePlayingURL: .constant(nil), tintColor: tintColor, barCount: barCount)
    }

    /// Creates a player for an audio file that reports its playback state to the parent view.
    ///
    /// - Parameters:
    ///   - audioURL: A local file URL of the audio to play.
    ///   - activePlayingURL: A binding that the player sets to `audioURL` when playback starts and
    ///     to `nil` when it is paused or the view disappears. Setting it to another URL from outside
    ///     stops this player.
    ///   - tintColor: The accent color of the button and the waveform. Defaults to the app accent color.
    ///   - barCount: The number of waveform bars. Defaults to `36`.
    public init(
        audioURL: URL,
        activePlayingURL: Binding<URL?>,
        tintColor: Color = .accentColor,
        barCount: Int = 36
    ) {
        self.audioURL = audioURL
        self._activePlayingURL = activePlayingURL
        self.tintColor = tintColor
        self.barCount = barCount
    }

    /// The content and behavior of the player.
    public var body: some View {
        HStack(spacing: 12) {
            playButton

            WVWaveformSlider(
                amplitudes: amplitudes,
                progress: Binding(
                    get: { audioManager.playbackProgress },
                    set: { audioManager.seek(to: $0) }
                ),
                activeColor: tintColor,
                inactiveColor: tintColor.opacity(0.2)
            ) {
                if !audioManager.isPlaying {
                    activePlayingURL = audioURL
                    audioManager.resume()
                }
            }
            .frame(height: 32)
            .opacity(isLoadingAmplitudes ? 0.4 : 1.0)

            Text(WVTimeFormatter.string(
                from: audioManager.isPlaying ? audioManager.currentTime : audioManager.duration
            ))
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .onChange(of: activePlayingURL) { _, newActiveURL in
            if newActiveURL != audioURL && audioManager.isPlaying {
                audioManager.stop()
            }
        }
        .onChange(of: audioManager.isPlaying) { _, isPlaying in
            if !isPlaying && activePlayingURL == audioURL {
                activePlayingURL = nil
            }
        }
        .onDisappear {
            if activePlayingURL == audioURL {
                activePlayingURL = nil
            }
            audioManager.stop()
        }
        .task(id: audioURL) {
            audioManager.load(url: audioURL)
            isLoadingAmplitudes = true
            amplitudes = await WVWaveformAnalyzer.extractAmplitudes(from: audioURL, samplesCount: barCount)
            isLoadingAmplitudes = false
        }
    }

    private var playButton: some View {
        Button {
            if audioManager.isPlaying {
                audioManager.pause()
            } else {
                activePlayingURL = audioURL
                audioManager.togglePlayback(for: audioURL)
            }
        } label: {
            Image(systemName: audioManager.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(audioManager.isPlaying ? Self.backgroundColor : tintColor)
                .frame(width: 36, height: 36)
                .background(audioManager.isPlaying ? tintColor : tintColor.opacity(0.15))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(audioManager.isPlaying ? "Pause" : "Play"))
    }

    private static var backgroundColor: Color {
        #if canImport(UIKit)
        Color(uiColor: .systemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
}
