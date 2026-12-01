# ``Wavy``

A lightweight SwiftUI audio player with a scrubbable waveform for voice messages and short recordings.

## Overview

Wavy gives you three levels of control:

- ``WVAudioPlayerView`` — a ready-to-use player: one line of code, no setup.
- ``WVPlaybackManager`` + ``WVWaveformSlider`` — building blocks for a fully custom player UI.
- ``WVWaveformAnalyzer`` — waveform extraction from an audio file, independent of any UI.

```swift
import SwiftUI
import Wavy

struct MessageView: View {
    let recordingURL: URL

    var body: some View {
        WVAudioPlayerView(audioURL: recordingURL, tintColor: .indigo)
            .padding()
    }
}
```

Only one Wavy player plays at a time: starting playback in one player stops the others.

## Topics

### Ready-made player

- ``WVAudioPlayerView``

### Building a custom player

- ``WVPlaybackManager``
- ``WVWaveformSlider``

### Waveform data

- ``WVWaveformAnalyzer``
