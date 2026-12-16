import Testing
@testable import Scorekeeper

@Test func interruptedTurnHoldsFractionalTime() {
    let start = ContinuousClock.now
    var clock = TurnClock()
    #expect(clock.seconds == 60)
    clock.toggle(at: start)
    clock.pause(at: start + .milliseconds(7_800))
    #expect(clock.seconds == 53)
    #expect(clock.action == "Resume")
    #expect(clock.tick(at: start + .seconds(90)) == nil)
    clock.toggle(at: start + .seconds(100))
    _ = clock.tick(at: start + .milliseconds(100_250))
    #expect(clock.seconds == 52)
    clock.reset()
    #expect(clock.seconds == 60)
    #expect(clock.action == "Start")
    #expect(!clock.running)
}

@Test func exactCuesAndFreshStart() {
    let start = ContinuousClock.now
    var clock = TurnClock(seconds: 30)
    clock.toggle(at: start)
    let cues = (0...60).compactMap { clock.tick(at: start + .milliseconds(500 * $0)) }
    #expect(cues == [.warning, .say(5), .say(4), .say(3), .say(2), .say(1), .buzzer])
    #expect(clock.seconds == 0)
    #expect(!clock.running)
    clock.pause(at: start + .seconds(40))
    #expect(clock.seconds == 0)
    clock.toggle(at: start + .seconds(42))
    #expect(clock.seconds == 30)
    #expect(clock.running)
}

@Test func cancelAndCommitRound() throws {
    var turn = Turn()
    let start = ContinuousClock.now
    turn.clock.toggle(at: start)
    turn.endRound(at: start + .seconds(21))
    turn.draft?.chooseWinner(.first)
    turn.draft?.add(13)
    turn.resumeRound()
    #expect(turn.draft == nil)
    #expect(turn.clock.action == "Resume")
    #expect(turn.clock.seconds == 39)
    turn.clock.toggle(at: start + .seconds(30))
    turn.endRound(at: start + .seconds(80))
    turn.resumeRound()
    #expect(turn.clock.seconds == 0)
    turn.endRound()
    turn.didSaveRound()
    #expect(turn.clock.seconds == 60)
    #expect(!turn.clock.running)
}
