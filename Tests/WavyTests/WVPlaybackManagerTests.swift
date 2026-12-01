//
//  WVPlaybackManagerTests.swift
//  WavyTests
//

import Foundation
import Testing
@testable import Wavy

@Suite("WVPlaybackManager")
@MainActor
struct WVPlaybackManagerTests {
    @Test("Starts in an idle state")
    func initialState() {
        let manager = WVPlaybackManager()
        #expect(manager.isPlaying == false)
        #expect(manager.currentTime == 0)
        #expect(manager.duration == 0)
        #expect(manager.playbackProgress == 0)
        #expect(manager.currentURL == nil)
        #expect(manager.configuresAudioSession == true)
    }

    @Test("Seek clamps progress to 0...1", arguments: [
        (-0.5, 0.0), (0.0, 0.0), (0.42, 0.42), (1.0, 1.0), (7.0, 1.0), (Double.nan, 0.0)
    ])
    func seekClamps(input: Double, expected: Double) {
        let manager = WVPlaybackManager()
        manager.seek(to: input)
        #expect(manager.playbackProgress == expected)
    }

    @Test("Resume without a loaded file does nothing")
    func resumeWithoutFile() {
        let manager = WVPlaybackManager()
        manager.resume()
        #expect(manager.isPlaying == false)
    }

    @Test("Loading a URL stores it and resets the position")
    func loadStoresURL() {
        let manager = WVPlaybackManager(configuresAudioSession: false)
        let url = URL(fileURLWithPath: "/tmp/sample.m4a")
        manager.seek(to: 0.5)
        manager.load(url: url)
        #expect(manager.currentURL == url)
        #expect(manager.playbackProgress == 0)
        #expect(manager.isPlaying == false)
    }
}

@Suite("WVTimeFormatter")
struct WVTimeFormatterTests {
    @Test("Formats times", arguments: [
        (0.0, "00:00"),
        (5.9, "00:05"),
        (65, "01:05"),
        (3_599, "59:59"),
        (3_661, "1:01:01"),
        (-3, "00:00"),
        (Double.nan, "00:00"),
        (Double.infinity, "00:00")
    ])
    func format(time: TimeInterval, expected: String) {
        #expect(WVTimeFormatter.string(from: time) == expected)
    }
}
