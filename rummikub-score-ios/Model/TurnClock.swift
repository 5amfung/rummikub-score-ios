struct TurnClock {
    enum Cue: Equatable {
        case warning, say(Int), buzzer
    }

    private enum Phase {
        case ready, running(until: ContinuousClock.Instant), paused(Duration), expired
    }

    private var phase = Phase.ready
    let duration: Int
    private(set) var seconds: Int

    init(seconds: Int = 60) {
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

    var running: Bool {
        if case .running = phase { return true }
        return false
    }

    var nextTick: ContinuousClock.Instant? {
        guard case .running(let deadline) = phase else { return nil }
        return deadline - .seconds(seconds - 1)
    }

    mutating func toggle(at now: ContinuousClock.Instant = .now) {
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
        _ = tick(at: now)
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
        seconds = next
        switch next {
        case 15: return .warning
        case 1...5: return .say(next)
        case 0:
            phase = .expired
            return .buzzer
        default: return nil
        }
    }
}

struct Turn {
    var clock = TurnClock()
    var draft: Draft?

    mutating func endRound(at now: ContinuousClock.Instant = .now) {
        clock.pause(at: now)
        draft = Draft()
    }

    mutating func resumeRound() {
        draft = nil
    }

    mutating func didSaveRound() {
        draft = nil
        clock.reset()
    }
}
