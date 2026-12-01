//
//  WVWaveformSlider.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import SwiftUI

/// A slider that renders an audio waveform as bars and lets the user scrub through it.
///
/// The part of the waveform before the current `progress` is drawn with `activeColor`,
/// the rest with `inactiveColor`. Dragging or tapping anywhere on the waveform changes the
/// position; the bound value is updated once, when the gesture ends, and then
/// `didUpdateProgress` is called.
///
/// ```swift
/// @State private var progress = 0.3
///
/// var body: some View {
///     WVWaveformSlider(
///         amplitudes: [0.2, 0.6, 1.0, 0.4, 0.8],
///         progress: $progress,
///         activeColor: .purple,
///         inactiveColor: .purple.opacity(0.2)
///     )
///     .frame(height: 32)
/// }
/// ```
///
/// Use ``WVWaveformAnalyzer/extractAmplitudes(from:samplesCount:)`` to get amplitudes for a file.
/// If `amplitudes` is empty, a flat placeholder waveform is shown.
public struct WVWaveformSlider: View {
    let amplitudes: [Float]
    @Binding var progress: Double

    var activeColor: Color
    var inactiveColor: Color
    var barSpacing: CGFloat
    var maxHeight: CGFloat

    var didUpdateProgress: () -> Void

    @State private var internalProgress: Double = 0.0
    @State private var isSliding = false

    /// Creates a waveform slider.
    ///
    /// - Parameters:
    ///   - amplitudes: Bar heights in the range `0...1`, one value per bar. Pass an empty array
    ///     to show a placeholder while the waveform is loading.
    ///   - progress: A binding to the playback position in the range `0...1`. It is written
    ///     when the user finishes dragging.
    ///   - activeColor: The color of the already played part of the waveform.
    ///   - inactiveColor: The color of the remaining part of the waveform.
    ///   - barSpacing: The horizontal spacing between bars, in points.
    ///   - maxHeight: The height of a bar with amplitude `1.0`, in points.
    ///   - didUpdateProgress: A closure called after the user finishes scrubbing and
    ///     `progress` has been updated.
    public init(
        amplitudes: [Float],
        progress: Binding<Double>,
        activeColor: Color = .blue,
        inactiveColor: Color = Color.blue.opacity(0.2),
        barSpacing: CGFloat = 3.0,
        maxHeight: CGFloat = 28.0,
        didUpdateProgress: @escaping () -> Void = {}
    ) {
        self.amplitudes = amplitudes
        self._progress = progress
        self.activeColor = activeColor
        self.inactiveColor = inactiveColor
        self.barSpacing = barSpacing
        self.maxHeight = maxHeight
        self.didUpdateProgress = didUpdateProgress
    }

    /// The content and behavior of the slider.
    public var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width

            ZStack(alignment: .leading) {
                waveform
                    .foregroundStyle(inactiveColor)

                waveform
                    .foregroundStyle(activeColor)
                    .mask(
                        Rectangle()
                            .size(width: width * CGFloat(internalProgress), height: geometry.size.height)
                    )
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard width > 0 else { return }
                        isSliding = true
                        let calculated = Double(value.location.x / width)
                        internalProgress = max(0.0, min(calculated, 1.0))
                    }
                    .onEnded { _ in
                        isSliding = false
                        commit(internalProgress)
                    }
            )
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Playback position"))
        .accessibilityValue(Text("\(Int((internalProgress * 100).rounded())) %"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                commit(min(internalProgress + 0.1, 1.0))
            case .decrement:
                commit(max(internalProgress - 0.1, 0.0))
            @unknown default:
                break
            }
        }
        .onAppear {
            internalProgress = progress
        }
        .onChange(of: progress) { _, newValue in
            if !isSliding {
                internalProgress = newValue
            }
        }
    }

    private func commit(_ value: Double) {
        internalProgress = value
        progress = value
        didUpdateProgress()
    }

    private var waveform: some View {
        HStack(spacing: barSpacing) {
            let data = amplitudes.isEmpty ? Array(repeating: Float(0.2), count: 30) : amplitudes
            ForEach(data.indices, id: \.self) { index in
                Capsule()
                    .frame(height: max(3.0, CGFloat(data[index]) * maxHeight))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
