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
    #expect(cues == [.warning, .beep, .beep, .beep, .beep, .beep, .buzzer])
    #expect(clock.seconds == 0)
    #expect(!clock.running)
    clock.pause(at: start + .seconds(40))
    #expect(clock.seconds == 0)
    clock.toggle(at: start + .seconds(42))
    #expect(clock.seconds == 30)
    #expect(clock.running)
}

@Test func deadlineRecoversAfterSlowFrame() {
    let start = ContinuousClock.now
    var clock = TurnClock(seconds: 30)
    clock.toggle(at: start)
    #expect(clock.nextTick == start + .seconds(1))
    #expect(clock.tick(at: start + .milliseconds(16_150)) == .warning)
    #expect(clock.seconds == 14)
    #expect(clock.nextTick == start + .seconds(17))
    #expect(clock.tick(at: start + .seconds(17)) == nil)
    #expect(clock.tick(at: start + .seconds(31)) == .buzzer)
    #expect(clock.nextTick == nil)
}

@Test func beepsMatchTheDisplayedSecondAcrossPause() {
    let start = ContinuousClock.now
    var clock = TurnClock(seconds: 30)
    clock.toggle(at: start)
    #expect(clock.tick(at: start + .seconds(15)) == .warning)
    #expect(clock.tick(at: start + .seconds(25)) == .beep)
    #expect(clock.seconds == 5)
    clock.pause(at: start + .milliseconds(25_500))
    clock.toggle(at: start + .milliseconds(35_500))
    #expect(clock.tick(at: start + .milliseconds(35_999)) == nil)
    for remaining in (1...4).reversed() {
        let now = start + .seconds(40 - remaining)
        #expect(clock.tick(at: now) == .beep)
        #expect(clock.seconds == remaining)
        #expect(clock.tick(at: now) == nil)
    }
    #expect(clock.tick(at: start + .seconds(40)) == .buzzer)
    #expect(clock.seconds == 0)
}

@Test func pauseAtAnUnprocessedThresholdRetainsTheCueOnce() {
    let now = ContinuousClock.now
    for (seconds, cue) in [(15, TurnClock.Cue.warning), (5, .beep), (0, .buzzer)] {
        var clock = TurnClock(seconds: 30)
        clock.toggle(at: now)
        clock.pause(at: now + .seconds(30 - seconds))
        #expect(clock.cueAtPause == cue)
        #expect(clock.seconds == seconds)
        clock.toggle(at: now + .seconds(40))
        #expect(clock.cueAtPause == nil)
        #expect(clock.tick(at: now + .seconds(40)) == nil)
        clock.pause(at: now + .seconds(40))
        #expect(clock.cueAtPause == nil)
    }
}

@Test func largestWholeSecondDurationSchedulesTheNextSecond() {
    let now = ContinuousClock.now
    var clock = TurnClock(seconds: Int.max)
    clock.toggle(at: now)
    #expect(clock.nextTick == now + .seconds(1))
    #expect(clock.tick(at: now + .seconds(1)) == nil)
    #expect(clock.seconds == Int.max - 1)
    clock.pause(at: now + .seconds(2))
    #expect(clock.seconds == Int.max - 2)
}
