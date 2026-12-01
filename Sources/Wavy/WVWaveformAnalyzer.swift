//
//  WVWaveformAnalyzer.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import AVFoundation
import Foundation

/// Extracts a compact, normalized waveform from an audio file.
///
/// The analyzer reads the first channel of the file, splits it into equal chunks and computes
/// the mean absolute amplitude of each chunk. The result is normalized so that the loudest
/// bar equals `1.0`, which makes it ready to pass to ``WVWaveformSlider``.
///
/// ```swift
/// let amplitudes = await WVWaveformAnalyzer.extractAmplitudes(from: fileURL, samplesCount: 40)
/// ```
///
/// - Important: Only local files readable by `AVAudioFile` are supported. The whole file is
///   decoded into memory, so the analyzer is intended for short recordings such as voice messages.
public enum WVWaveformAnalyzer {
    /// Reads an audio file and returns normalized amplitudes for drawing a waveform.
    ///
    /// The work runs on a background task, so it is safe to call from the main actor.
    ///
    /// - Parameters:
    ///   - url: A local file URL of an audio file supported by `AVAudioFile`
    ///     (for example, `m4a`, `wav`, `caf`, `mp3`).
    ///   - samplesCount: The desired number of bars. Defaults to `36`.
    /// - Returns: Up to `samplesCount` values in the range `0...1`, or an empty array if the file
    ///   cannot be read, is empty, or `samplesCount` is not positive. Very short files may produce
    ///   fewer values than requested.
    public static func extractAmplitudes(from url: URL, samplesCount: Int = 36) async -> [Float] {
        guard samplesCount > 0 else { return [] }
        return await Task.detached(priority: .userInitiated) {
            guard let file = try? AVAudioFile(forReading: url) else { return [] }

            let format = file.processingFormat
            let frameCount = AVAudioFrameCount(clamping: file.length)
            guard frameCount > 0,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
                return []
            }

            do {
                try file.read(into: buffer)
            } catch {
                return []
            }

            guard let floatChannelData = buffer.floatChannelData else { return [] }
            let samples = UnsafeBufferPointer(start: floatChannelData[0], count: Int(buffer.frameLength))
            return downsample(samples, into: samplesCount)
        }.value
    }

    /// Splits raw samples into `barCount` chunks and returns their normalized mean absolute values.
    static func downsample<Samples: RandomAccessCollection>(
        _ samples: Samples,
        into barCount: Int
    ) -> [Float] where Samples.Element == Float, Samples.Index == Int {
        guard barCount > 0, !samples.isEmpty else { return [] }

        let sampleCount = samples.count
        let samplesPerBar = max(1, sampleCount / barCount)
        var result: [Float] = []
        result.reserveCapacity(barCount)

        for barIndex in 0..<barCount {
            let start = samples.startIndex + barIndex * samplesPerBar
            guard start < samples.endIndex else { break }
            let end = min(start + samplesPerBar, samples.endIndex)

            var sum: Float = 0
            for index in start..<end {
                sum += abs(samples[index])
            }
            result.append(sum / Float(end - start))
        }

        let maxAmplitude = result.max() ?? 0
        guard maxAmplitude > 0 else { return result.map { _ in 0 } }
        return result.map { $0 / maxAmplitude }
    }
}
