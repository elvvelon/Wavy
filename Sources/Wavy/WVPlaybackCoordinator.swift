//
//  WVPlaybackCoordinator.swift
//  Wavy
//
//  Created by vvelon on 01.12.2026.
//

import Foundation

/// Internal registry that guarantees only one ``WVPlaybackManager`` plays at a time.
///
/// When a manager starts playing, the previously active manager (if any) is stopped.
/// This type is an implementation detail and is intentionally not part of the public API.
@MainActor
final class WVPlaybackCoordinator {
    static let shared = WVPlaybackCoordinator()

    private weak var activeManager: WVPlaybackManager?

    private init() {}

    func willStartPlayback(for manager: WVPlaybackManager) {
        if let current = activeManager, current !== manager {
            current.stop()
        }
        activeManager = manager
    }

    func didStopPlayback(for manager: WVPlaybackManager) {
        if activeManager === manager {
            activeManager = nil
        }
    }
}
