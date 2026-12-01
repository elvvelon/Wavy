# Wavy

A lightweight SwiftUI audio player with a scrubbable waveform — like voice messages in messengers.

![Swift 6.2](https://img.shields.io/badge/Swift-6.2-orange)
![Platforms](https://img.shields.io/badge/platforms-iOS%2017%2B%20%7C%20macOS%2014%2B-blue)
![SPM](https://img.shields.io/badge/SPM-compatible-brightgreen)

## Features

- **One-line player** — `WVAudioPlayerView(audioURL:)` gives you a play/pause button, a waveform and a time label.
- **Scrubbable waveform** — tap or drag anywhere on the waveform to seek; VoiceOver-adjustable.
- **Automatic waveform extraction** — `WVWaveformAnalyzer` reads a local audio file and returns normalized bar heights.
- **Exclusive playback** — starting one player automatically stops any other Wavy player in the app.
- **Building blocks for custom UI** — use `WVPlaybackManager` (an `@Observable` wrapper around `AVPlayer`) and `WVWaveformSlider` separately.
- **Swift 6 concurrency-safe** — all UI and playback types are `@MainActor`; heavy decoding runs in the background.
- **No third-party runtime dependencies** — only SwiftUI and AVFoundation.

## Requirements

| | Minimum |
|---|---|
| iOS | 17.0 |
| macOS | 14.0 |
| Swift | 6.2 |
| Xcode | 26 |

## Installation

### Swift Package Manager (Xcode)

1. **File → Add Package Dependencies…**
2. Enter the repository URL: `https://github.com/vvelon/Wavy`
3. Choose **Up to Next Major Version** starting from `1.0.0`.

### Swift Package Manager (`Package.swift`)

```swift
dependencies: [
    .package(url: "https://github.com/vvelon/Wavy", from: "1.0.0")
],
targets: [
    .target(
        name: "MyApp",
        dependencies: ["Wavy"]
    )
]
```

## Usage

### Ready-made player

```swift
import SwiftUI
import Wavy

struct VoiceMessageView: View {
    let recordingURL: URL

    var body: some View {
        WVAudioPlayerView(audioURL: recordingURL, tintColor: .indigo)
            .padding()
    }
}
```

Parameters:

| Parameter | Default | Description |
|---|---|---|
| `audioURL` | — | Local file URL of the audio. |
| `activePlayingURL` | — (optional init) | `Binding<URL?>` set to the URL that is currently playing, or `nil`. |
| `tintColor` | `.accentColor` | Color of the button and the waveform. |
| `barCount` | `36` | Number of waveform bars. |

### Tracking which file is playing

```swift
struct RecordingsList: View {
    let recordings: [URL]
    @State private var playingURL: URL?

    var body: some View {
        List(recordings, id: \.self) { url in
            WVAudioPlayerView(audioURL: url, activePlayingURL: $playingURL)
                .listRowBackground(url == playingURL ? Color.yellow.opacity(0.1) : nil)
        }
        .toolbar {
            Button("Stop all") { playingURL = nil }
        }
    }
}
```

Setting the binding to `nil` (or another URL) from outside stops the player.

### Custom player UI

```swift
struct CustomPlayer: View {
    let url: URL
    @State private var manager = WVPlaybackManager()
    @State private var amplitudes: [Float] = []

    var body: some View {
        VStack {
            WVWaveformSlider(
                amplitudes: amplitudes,
                progress: Binding(
                    get: { manager.playbackProgress },
                    set: { manager.seek(to: $0) }
                ),
                activeColor: .pink,
                inactiveColor: .pink.opacity(0.2),
                barSpacing: 2,
                maxHeight: 40
            )
            .frame(height: 44)

            Button(manager.isPlaying ? "Pause" : "Play") {
                manager.togglePlayback(for: url)
            }
        }
        .task {
            manager.load(url: url)
            amplitudes = await WVWaveformAnalyzer.extractAmplitudes(from: url, samplesCount: 50)
        }
        .onDisappear { manager.stop() }
    }
}
```

### Only the waveform data

```swift
let bars: [Float] = await WVWaveformAnalyzer.extractAmplitudes(from: fileURL, samplesCount: 40)
// bars.count <= 40, every value in 0...1, loudest bar == 1.0
```

### Audio session

By default `WVPlaybackManager` sets the `AVAudioSession` category to `.playback` and activates it right before playing (iOS only). If your app manages the session itself (e.g. it also records audio), opt out:

```swift
@State private var manager = WVPlaybackManager(configuresAudioSession: false)
```

## API overview

| Symbol | Kind | Purpose |
|---|---|---|
| `WVAudioPlayerView` | `struct`, `View` | Ready-made player. |
| `WVPlaybackManager` | `final class`, `@Observable`, `@MainActor` | Playback state and control (`load`, `togglePlayback`, `resume`, `pause`, `stop`, `seek`). |
| `WVWaveformSlider` | `struct`, `View` | Scrubbable waveform bound to a `0...1` progress. |
| `WVWaveformAnalyzer` | `enum` | `extractAmplitudes(from:samplesCount:)`. |

Full API reference is available as DocC documentation: in Xcode choose **Product → Build Documentation**.

## Limitations

- The waveform is computed only for **local** files readable by `AVAudioFile`; remote URLs play with a placeholder waveform.
- The whole file is decoded into memory to build the waveform, so Wavy is intended for short recordings.

## AI agents

The repository ships an [Agent Skill](https://agentskills.io/specification) at [`skills/wavy/SKILL.md`](skills/wavy/SKILL.md) that teaches AI coding agents how to use Wavy. Contributor instructions for agents are in [`AGENTS.md`](AGENTS.md).

## Contributing

```bash
swift build
swift test
swiftlint
```

Linting is configured in [`.swiftlint.yml`](.swiftlint.yml) and run locally via the SwiftLint CLI (`brew install swiftlint`) so downstream package consumers have zero build-plugin overhead. Please keep the build free of warnings and document every `public` symbol with `///` comments.

## License

Wavy is available under the MIT license. See [LICENSE](LICENSE) for details.
