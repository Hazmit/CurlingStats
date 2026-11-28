import Foundation
import Observation

enum TimerKind: String, CaseIterable, Identifiable {
    case split
    case hogToHog

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .split: return "Split"
        case .hogToHog: return "Hog–Hog"
        }
    }

    var hint: String {
        switch self {
        case .split: return "Back line → near hog"
        case .hogToHog: return "Near hog → far hog"
        }
    }
}

@Observable
@MainActor
final class ShotTimerModel {
    var activeKind: TimerKind?
    var elapsed: TimeInterval = 0
    var splitResult: TimeInterval?
    var hogToHogResult: TimeInterval?

    private var startedAt: Date?
    private var ticker: Timer?

    var isRunning: Bool { activeKind != nil }

    var displayElapsed: String {
        format(elapsed)
    }

    func toggle(_ kind: TimerKind) {
        if activeKind == kind {
            stop(save: true)
            // The split ends at the near hog, which is exactly where hog-to-hog begins.
            if kind == .split {
                start(.hogToHog)
            }
        } else {
            if activeKind != nil {
                stop(save: true)
            }
            start(kind)
        }
    }

    func start(_ kind: TimerKind) {
        activeKind = kind
        startedAt = .now
        elapsed = 0
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    func stop(save: Bool) {
        tick()
        guard let kind = activeKind else { return }
        if save {
            switch kind {
            case .split: splitResult = elapsed
            case .hogToHog: hogToHogResult = elapsed
            }
        }
        activeKind = nil
        startedAt = nil
        ticker?.invalidate()
        ticker = nil
    }

    func resetResults() {
        stop(save: false)
        splitResult = nil
        hogToHogResult = nil
        elapsed = 0
    }

    private func tick() {
        guard let startedAt else { return }
        elapsed = Date.now.timeIntervalSince(startedAt)
    }

    func format(_ value: TimeInterval?) -> String {
        guard let value else { return "—" }
        return format(value)
    }

    func format(_ value: TimeInterval) -> String {
        String(format: "%.2f", value)
    }
}
