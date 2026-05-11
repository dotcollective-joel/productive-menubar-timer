import Foundation
import CoreGraphics

/// Polls system idle time so the app can prompt the user to discard time-away minutes
/// from a running timer. Wired up by callers (e.g. AppState) once polish is enabled.
@Observable
@MainActor
final class IdleMonitor {
    var idleSeconds: TimeInterval = 0
    private var task: Task<Void, Never>?

    func start(thresholdSeconds: TimeInterval, onIdleDetected: @escaping (TimeInterval) -> Void) {
        stop()
        task = Task { [weak self] in
            var notified = false
            while !Task.isCancelled {
                let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
                self?.idleSeconds = idle
                if idle >= thresholdSeconds {
                    if !notified {
                        notified = true
                        onIdleDetected(idle)
                    }
                } else {
                    notified = false
                }
                try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
