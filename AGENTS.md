# AGENTS.md

Instructions for AI agents (and humans) working on the **Wavy** framework itself.
For instructions on *using* Wavy in an app, see [`skills/wavy/SKILL.md`](skills/wavy/SKILL.md).

## Project overview

Wavy is a Swift Package (SwiftUI + AVFoundation) that provides an audio player with a scrubbable waveform.

```
Package.swift                 # SPM manifest, swift-tools-version 6.2, iOS 17+ / macOS 14+
Sources/Wavy/
  WVAudioPlayerView.swift     # public: ready-made player view
  WVPlaybackManager.swift     # public: @Observable @MainActor AVPlayer wrapper
  WVWaveformSlider.swift      # public: scrubbable waveform view
  WVWaveformAnalyzer.swift    # public: amplitude extraction (+ internal `downsample`)
  WVPlaybackCoordinator.swift # internal: ensures only one manager plays at a time
  WVTimeFormatter.swift       # internal: mm:ss formatting
  Wavy.docc/Wavy.md           # DocC landing page
Tests/WavyTests/              # Swift Testing tests
skills/wavy/SKILL.md          # Agent Skill for framework *users*
.swiftlint.yml                # SwiftLint config (run locally via CLI)
```

## Build & test

```bash
swift build                 # builds the library
swift build --build-tests   # also builds tests
swift test                  # runs Swift Testing suites on macOS
swiftlint                   # lints locally using .swiftlint.yml (brew install swiftlint)
```

iOS build check (requires Xcode):

```bash
xcodebuild -scheme Wavy -destination 'generic/platform=iOS Simulator' build
```

DocC:

```bash
xcodebuild docbuild -scheme Wavy -destination 'generic/platform=iOS Simulator'
```

Agent Skill validation (after any change to the public API or the skill):

```bash
pip install skills-ref
agentskills validate skills/wavy
```

## Definition of done

1. `swift build --build-tests` and `swiftlint` finish with **zero warnings**.
2. `swift test` passes.
3. Every `public` symbol has a `///` DocC comment (enforced by SwiftLint `missing_docs`).
4. `README.md` and `skills/wavy/SKILL.md` reflect the current public API — update them in the same change.
5. `agentskills validate skills/wavy` passes.

## Code rules

- **Swift 6 strict concurrency.** UI and playback types are `@MainActor`. Do not use `@unchecked Sendable`
  or `nonisolated(unsafe)` without a written justification.
- **Minimal public API.** Make a symbol `public` only if app developers need it. Helpers stay `internal`
  (tests use `@testable import Wavy`). Nothing is `open`: classes are `final`; extend behavior via composition.
- **Public mutable state is read-only from outside**: use `public private(set) var`.
- **Do not break API without a major version bump** (see Versioning). Prefer adding parameters with default values.
- Prefix public types with `WV`.
- Use `foregroundStyle` (not `foregroundColor`), `onChange(of:) { old, new in }` (iOS 17 API).
- Platform-specific code goes behind `#if os(iOS)` / `#if canImport(UIKit)` so the package builds on macOS too.
- Mark properties of `@Observable` classes that should not trigger UI updates with `@ObservationIgnored`.
- No third-party dependencies in `Package.swift`. SwiftLint is configured via `.swiftlint.yml` and run locally.
- Imports are sorted alphabetically (`sorted_imports`), lines ≤ 120 characters.
- Keep the file header comment style used in existing files.

## Tests

- Framework: **Swift Testing** (`import Testing`, `@Test`, `#expect`), not XCTest.
- Put pure logic into `internal` functions so it can be tested without audio hardware
  (see `WVWaveformAnalyzer.downsample` and `WVTimeFormatter`).
- Tests that need audio files must generate them in `FileManager.default.temporaryDirectory` and clean up.
- Do not write tests that require actual audio playback or network access.

## Versioning & releases

- [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`, git tags without a `v` prefix (e.g. `1.0.0`).
- Breaking public API change → MAJOR, new backwards-compatible API → MINOR, fixes → PATCH.
- Release: make sure the Definition of done is met, then `git tag 1.0.0 && git push origin 1.0.0`.
- Distribution is SPM only (no CocoaPods).
