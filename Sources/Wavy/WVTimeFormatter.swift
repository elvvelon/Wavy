//
//  WVTimeFormatter.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import Foundation

/// Formats playback times as `mm:ss` (or `h:mm:ss` for long audio).
enum WVTimeFormatter {
    static func string(from time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "00:00" }
        let totalSeconds = Int(time)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
