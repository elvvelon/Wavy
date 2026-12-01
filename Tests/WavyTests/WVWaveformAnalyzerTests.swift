//
//  WVWaveformAnalyzerTests.swift
//  WavyTests
//

import AVFoundation
import Foundation
import Testing
@testable import Wavy

@Suite("WVWaveformAnalyzer")
struct WVWaveformAnalyzerTests {
    @Test("Returns an empty array for empty input or non-positive bar count")
    func emptyInput() {
        #expect(WVWaveformAnalyzer.downsample([Float](), into: 10).isEmpty)
        #expect(WVWaveformAnalyzer.downsample([Float](repeating: 1, count: 10), into: 0).isEmpty)
        #expect(WVWaveformAnalyzer.downsample([Float](repeating: 1, count: 10), into: -3).isEmpty)
    }

    @Test("Normalizes so the loudest bar equals 1")
    func normalization() {
        let samples: [Float] = [0.1, -0.1, 0.5, -0.5, 0.25, 0.25]
        let bars = WVWaveformAnalyzer.downsample(samples, into: 3)
        #expect(bars == [0.2, 1.0, 0.5])
    }

    @Test("Silence produces zero bars instead of NaN")
    func silence() {
        let bars = WVWaveformAnalyzer.downsample([Float](repeating: 0, count: 100), into: 4)
        #expect(bars == [0, 0, 0, 0])
    }

    @Test("Produces at most the requested number of bars")
    func barCount() {
        let samples = (0..<1_000).map { Float(sin(Double($0) / 10)) }
        #expect(WVWaveformAnalyzer.downsample(samples, into: 36).count == 36)
        #expect(WVWaveformAnalyzer.downsample([Float](repeating: 1, count: 5), into: 36).count == 5)
    }

    @Test("Returns an empty array for an unreadable file")
    func unreadableFile() async {
        let url = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).m4a")
        #expect(await WVWaveformAnalyzer.extractAmplitudes(from: url).isEmpty)
    }

    @Test("Extracts amplitudes from a real audio file")
    func realFile() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try Self.writeRamp(to: url, frameCount: 4_410)

        let bars = await WVWaveformAnalyzer.extractAmplitudes(from: url, samplesCount: 10)
        #expect(bars.count == 10)
        #expect(bars.last == 1.0)
        #expect(bars.allSatisfy { (0...1).contains($0) })
        #expect(bars == bars.sorted())
    }

    /// Writes a mono file whose amplitude grows linearly from 0 to 1.
    private static func writeRamp(to url: URL, frameCount: AVAudioFrameCount) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        let channel = try #require(buffer.floatChannelData?[0])
        for index in 0..<Int(frameCount) {
            channel[index] = Float(index) / Float(frameCount)
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}
