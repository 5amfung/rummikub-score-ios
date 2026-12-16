struct TurnClock: Equatable {
    static let defaultSeconds = 60
    static let minimumSeconds = 30

    enum Cue: String, CaseIterable, Sendable {
        case warning = "TurnWarning"
        case beep = "TurnBeep"
        case buzzer = "TurnBuzzer"
    }

    private enum Phase: Equatable {
        case ready, running(until: ContinuousClock.Instant), paused(Duration), expired
    }

    private var phase = Phase.ready
    private(set) var cueAtPause: Cue?
    let duration: Int
    private(set) var seconds: Int

    init(seconds: Int = TurnClock.defaultSeconds) {
        duration = seconds
        self.seconds = seconds
    }

    var action: String {
        switch phase {
        case .ready, .expired: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }

    var status: String {
        switch phase {
        case .ready: "Ready"
        case .running: "Playing"
        case .paused: "Paused"
        case .expired: "Time’s up"
        }
    }

    var running: Bool {
        if case .running = phase { return true }
        return false
    }

    var nextTick: ContinuousClock.Instant? {
        guard case .running(let deadline) = phase else { return nil }
        return deadline - .seconds(seconds - 1)
    }

    mutating func toggle(at now: ContinuousClock.Instant = .now) {
        cueAtPause = nil
        switch phase {
        case .ready, .expired:
            seconds = duration
            phase = .running(until: now + .seconds(duration))
        case .paused(let remaining):
            phase = .running(until: now + remaining)
        case .running:
            pause(at: now)
        }
    }

    mutating func pause(at now: ContinuousClock.Instant = .now) {
        guard case .running(let deadline) = phase else { return }
        cueAtPause = tick(at: now)
        if seconds > 0 { phase = .paused(deadline - now) }
    }

    mutating func reset() {
        self = TurnClock(seconds: duration)
    }

    mutating func tick(at now: ContinuousClock.Instant = .now) -> Cue? {
        guard case .running(let deadline) = phase else { return nil }
        let remaining = max(.zero, deadline - now).components
        let next = Int(remaining.seconds) + (remaining.attoseconds > 0 ? 1 : 0)
        guard next != seconds else { return nil }
        let crossedWarning = seconds > 15 && next <= 15
        seconds = next
        switch next {
        case 1...5: return .beep
        case 0:
            phase = .expired
            return .buzzer
        default: return crossedWarning ? .warning : nil
        }
    }
}
