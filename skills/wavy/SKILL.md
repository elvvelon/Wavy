---
name: wavy
description: Adds a SwiftUI audio player with a scrubbable waveform (voice-message style) using the Wavy Swift package. Use when an iOS 17+/macOS 14+ SwiftUI app needs to play local audio recordings with a waveform, show a waveform slider, extract waveform amplitudes from an audio file, or control AVPlayer playback through an @Observable manager.
license: MIT
compatibility: Requires Swift 6.2+, Xcode 26+, iOS 17+ or macOS 14+. Distributed via Swift Package Manager.
metadata:
  version: "1.0.0"
---

# Wavy

Wavy is a lightweight SwiftUI package for playing short audio recordings with a scrubbable waveform.
Public API (everything else is internal):

| Symbol | Kind | Use it for |
|---|---|---|
| `WVAudioPlayerView` | SwiftUI `View` | Drop-in player: play/pause button + waveform + time label. |
| `WVPlaybackManager` | `@Observable @MainActor final class` | Playback state and control for custom UIs. |
| `WVWaveformSlider` | SwiftUI `View` | Scrubbable waveform bound to a `0...1` progress. |
| `WVWaveformAnalyzer` | `enum` (static API) | Extract normalized amplitudes from a local audio file. |

## Installation

In `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/vvelon/Wavy", from: "1.0.0")
],
targets: [
    .target(name: "MyApp", dependencies: ["Wavy"])
]
```

In Xcode: File → Add Package Dependencies… → `https://github.com/vvelon/Wavy`. Then `import Wavy`.

## Drop-in player — `WVAudioPlayerView`

```swift
import SwiftUI
import Wavy

struct VoiceMessageView: View {
    let recordingURL: URL   // local file URL

    var body: some View {
        WVAudioPlayerView(audioURL: recordingURL, tintColor: .indigo, barCount: 36)
    }
}
```

Initializers:

```swift
init(audioURL: URL, tintColor: Color = .accentColor, barCount: Int = 36)
init(audioURL: URL, activePlayingURL: Binding<URL?>, tintColor: Color = .accentColor, barCount: Int = 36)
```

Use the `activePlayingURL` variant when the parent needs to know what is playing. The view sets the binding
to its URL when playback starts and to `nil` when it pauses, finishes or disappears. Setting the binding to
another URL or `nil` from outside stops the player:

```swift
@State private var playingURL: URL?

List(recordings, id: \.self) { url in
    WVAudioPlayerView(audioURL: url, activePlayingURL: $playingURL)
}
Button("Stop") { playingURL = nil }
```

## Custom UI — `WVPlaybackManager` + `WVWaveformSlider`

`WVPlaybackManager` members:

- Read-only state: `isPlaying: Bool`, `currentTime: TimeInterval`, `duration: TimeInterval`,
  `playbackProgress: Double` (`0...1`), `currentURL: URL?`.
- Settings: `configuresAudioSession: Bool` (default `true`; sets `.playback` category on iOS before playing).
- `init(configuresAudioSession: Bool = true)`
- `load(url:)` — prepares a file (no-op if the same URL is already loaded); `duration` arrives asynchronously.
- `togglePlayback(for:)` — loads the URL if needed, then plays/pauses.
- `resume()`, `pause()`, `stop()` (stop rewinds to 0), `seek(to: Double)` (fraction, clamped to `0...1`).

`WVWaveformSlider` initializer:

```swift
init(
    amplitudes: [Float],              // 0...1 per bar; [] shows a placeholder
    progress: Binding<Double>,        // 0...1, written when the drag ends
    activeColor: Color = .blue,
    inactiveColor: Color = Color.blue.opacity(0.2),
    barSpacing: CGFloat = 3.0,
    maxHeight: CGFloat = 28.0,        // height of a bar with amplitude 1.0
    didUpdateProgress: @escaping () -> Void = {}   // called after scrubbing ends
)
```

Example:

```swift
struct CustomPlayer: View {
    let url: URL
    @State private var manager = WVPlaybackManager()
    @State private var amplitudes: [Float] = []

    var body: some View {
        HStack {
            Button {
                manager.togglePlayback(for: url)
            } label: {
                Image(systemName: manager.isPlaying ? "pause.fill" : "play.fill")
            }
            WVWaveformSlider(
                amplitudes: amplitudes,
                progress: Binding(
                    get: { manager.playbackProgress },
                    set: { manager.seek(to: $0) }
                ),
                activeColor: .pink,
                inactiveColor: .pink.opacity(0.2)
            )
            .frame(height: 32)
        }
        .task {
            manager.load(url: url)
            amplitudes = await WVWaveformAnalyzer.extractAmplitudes(from: url, samplesCount: 40)
        }
        .onDisappear { manager.stop() }
    }
}
```

## Waveform data — `WVWaveformAnalyzer`

```swift
let bars: [Float] = await WVWaveformAnalyzer.extractAmplitudes(from: fileURL, samplesCount: 40)
```

Returns up to `samplesCount` values in `0...1` (loudest bar = `1.0`). Returns `[]` if the file can't be read,
is empty, or `samplesCount <= 0`. Runs off the main actor; safe to `await` from a view's `.task`.

## Rules

- Only one Wavy player plays at a time app-wide; calling `resume()` on one manager stops the others.
  Don't build your own "stop other players" logic.
- Store `WVPlaybackManager` in `@State` (or another long-lived owner), never as a plain `let`/computed value
  in a view body — otherwise it is recreated on every render and playback stops.
- `WVPlaybackManager` is `@MainActor`: call it from views or `@MainActor` code.
- Pass **local file URLs** for waveforms. Remote URLs can be played by the manager, but
  `WVWaveformAnalyzer` returns `[]` for them.
- Call `stop()` in `.onDisappear` when using `WVPlaybackManager` directly (`WVAudioPlayerView` does it itself).
- If the app records audio or manages `AVAudioSession` itself, create the manager with
  `WVPlaybackManager(configuresAudioSession: false)`.
- Give `WVWaveformSlider` and `WVAudioPlayerView` an explicit height if the layout is ambiguous
  (`WVWaveformSlider` uses a `GeometryReader` and expands to fill available space).

## Common mistakes

- ❌ Subclassing `WVPlaybackManager` — it's `final`. ✅ Wrap it or observe its properties.
- ❌ Setting `isPlaying`/`currentTime`/`playbackProgress` directly — they are `private(set)`.
  ✅ Use `resume()`, `pause()`, `stop()`, `seek(to:)`.
- ❌ Passing seconds to `seek(to:)`. ✅ It takes a fraction: `manager.seek(to: seconds / manager.duration)`.
- ❌ Expecting `duration` right after `load(url:)`. ✅ It is `0` until loaded asynchronously; observe it.
- ❌ Calling `WVWaveformAnalyzer.extractAmplitudes` without `await` or in `body`. ✅ Call it in `.task {}`.
- ❌ Passing amplitudes outside `0...1` to `WVWaveformSlider` — bars will overflow `maxHeight`. ✅ Normalize first.
- ❌ Using `WVPlaybackCoordinator` or `WVTimeFormatter` — they are internal and not available.
- ❌ Adding Wavy via CocoaPods — it is distributed only through Swift Package Manager.
