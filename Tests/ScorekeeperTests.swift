import Foundation
import Testing
@testable import Scorekeeper

private let names = Four("Ana", "Bo", "Cy", "Dee")

private func round(wonBy winner: Seat = .fourth, penalties: [Int] = [10, 20, 30]) throws -> Round {
    var draft = Draft()
    draft.chooseWinner(winner)
    for (seat, value) in zip(Seat.allCases.filter { $0 != winner }, penalties) {
        draft.select(seat)
        draft.add(value)
    }
    return try #require(draft.round)
}

@Test func tileStacksAndWinner() throws {
    var draft = Draft()
    draft.chooseWinner(.fourth)
    draft.select(.first)
    draft.add(1)
    draft.add(2)
    #expect(draft.scores[.first] == -3)
    draft.select(.second)
    draft.add(100)
    draft.add(100)
    draft.backspace()
    #expect(draft.scores.values == [-3, -100, 0, 103])
    #expect(draft.round == nil)
    draft.clear()
    draft.add(8)
    draft.add(100)
    draft.backspace()
    draft.select(.third)
    draft.add(30)
    #expect(draft.round?.scores.values == [-3, -8, -30, 41])
    draft.chooseWinner(.third)
    #expect(draft.round == nil)
    draft.select(.fourth)
    draft.add(20)
    #expect(draft.round?.scores.values == [-3, -8, 31, -20])
    #expect(try round().scores.values == [-10, -20, -30, 60])
}

private func withStore(_ verify: (Scorebook, URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appending(path: "games.json")
    try verify(Scorebook(file: url), url)
}

@Test func resumeAndCorrectBeyondTwentyRounds() throws {
    try withStore { book, file in
        try book.start(names)
        let first = try #require(book.activeID)
        for _ in 1...20 { try book.save(round(), game: first) }
        var correction = Draft(editing: book.games[0].rounds[1])
        correction.select(.first)
        correction.clear()
        correction.add(100)
        try book.save(#require(correction.round), game: first, replacing: 1)
        #expect(book.games[0].rounds.count == 20)
        #expect(book.games[0].totals.values == [-290, -400, -600, 1290])
        try book.start(Four("E", "F", "G", "H"))
        let restored = try Scorebook(file: file)
        #expect(restored.games.count == 2)
        #expect(restored.activeID == restored.games[0].id)
        #expect(restored.games[0].totals.values == [0, 0, 0, 0])
        #expect(restored.games[1].names.values == names.values)
        #expect(restored.games[1].rounds[1].scores.values == [-100, -20, -30, 150])
        try restored.activate(first)
        try restored.save(round(wonBy: .first), game: first)
        try restored.activate(nil)
        let finished = try Scorebook(file: file)
        #expect(finished.activeID == nil)
        let game = try #require(finished.games.first { $0.id == first })
        #expect(game.rounds.count == 21)
        #expect(game.totals.values == [-230, -410, -620, 1260])
        #expect(game.standings.first?.seat == .fourth)
    }
}

@Test func positiveMedalsUseDistinctTotals() throws {
    try withStore { book, _ in
        try book.start(names)
        let id = try #require(book.activeID)
        #expect(book.games[0].standings.allSatisfy { $0.medal == nil })
        for seat in [Seat.first, .second] {
            try book.save(round(wonBy: seat, penalties: [10, 10, 35]), game: id)
        }
        try book.save(round(wonBy: .third, penalties: [10, 10, 35]), game: id)
        #expect(book.games[0].standings.map(\.medal) == [.gold, .gold, .gold, nil])
        try book.save(round(wonBy: .third, penalties: [5, 5, 10]), game: id, replacing: 2)
        #expect(book.games[0].standings.map(\.medal) == [.gold, .gold, nil, nil])
        try book.save(round(wonBy: .third, penalties: [5, 5, 20]), game: id, replacing: 2)
        #expect(book.games[0].totals.values == [40, 40, 10, -90])
        #expect(book.games[0].standings.map(\.medal) == [.gold, .gold, .silver, nil])
        try book.save(round(wonBy: .third, penalties: [1, 9, 20]), game: id, replacing: 2)
        #expect(book.games[0].standings.map(\.medal) == [.gold, .silver, .bronze, nil])
    }
}

@Test func failureKeepsLastSavedGameAndProtectsUnreadableData() throws {
    try withStore { book, file in
        #expect(throws: Scorebook.InvalidInput.self) { try book.start(Four(" ", "B", "C", "D")) }
        try book.start(names)
        let id = book.activeID
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try book.activate(nil) }
        #expect(book.activeID == id)
        try FileManager.default.removeItem(at: file)
        try Data("broken".utf8).write(to: file)
        #expect(throws: DecodingError.self) { try Scorebook(file: file) }
    }
}

@Test func customDurationSurvivesRelaunch() throws {
    try withStore { book, file in
        #expect(book.seconds == 60)
        #expect(throws: Scorebook.InvalidInput.self) { try book.configure(seconds: 29) }
        try book.configure(seconds: 91)
        #expect(try Scorebook(file: file).seconds == 91)
    }
}

@Test func cancelAndCommitRound() throws {
    try withStore { book, file in
        let session = Session(book: book)
        session.names = names
        session.start()
        let start = ContinuousClock.now
        session.clock.toggle(at: start)
        session.scoreRound(at: start + .seconds(21))
        session.draft.chooseWinner(.first)
        session.draft.add(13)
        session.clock.reset()
        session.cancelEntry()
        #expect(session.screen == .play)
        #expect(session.draft.winner == nil)
        #expect(session.clock.action == "Resume")
        #expect(session.clock.seconds == 39)
        #expect(session.game?.rounds.isEmpty == true)
        session.clock.toggle(at: start + .seconds(30))
        session.scoreRound(at: start + .seconds(80))
        session.cancelEntry()
        #expect(session.clock.seconds == 0)
        session.scoreRound()
        session.draft = Draft(editing: try round())
        session.saveEntry()
        #expect(session.clock.seconds == 60)
        #expect(!session.clock.running)
        #expect(session.screen == .play)
        session.setActive(false)
        #expect(session.screen == .standings)
        session.showRounds()
        session.edit(0, round: try #require(session.game?.rounds.first))
        session.draft.select(.first)
        session.draft.add(100)
        session.saveEntry()
        #expect(session.screen == .rounds)
        session.backToGame()
        #expect(session.game?.totals.values == [-110, -20, -30, 160])
        let reopened = Session(book: try Scorebook(file: file))
        #expect(reopened.screen == .history)
        reopened.open(try #require(reopened.book.games.first))
        #expect(reopened.screen == .standings)
        reopened.setActive(true)
        #expect(reopened.screen == .play)
        reopened.scoreRound()
        reopened.draft = Draft(editing: try round())
        reopened.saveEntry()
        reopened.setActive(false)
        #expect(reopened.game?.totals.values == [-120, -40, -60, 220])
    }
}

@Test func saveFailureLeavesDraftAvailableToRetry() throws {
    try withStore { book, file in
        let session = Session(book: book)
        session.names = names
        session.start()
        session.scoreRound()
        session.draft = Draft(editing: try round())
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        session.saveEntry()
        #expect(session.error != nil)
        #expect(session.game?.rounds.count == 0)
        #expect(session.draft.round?.scores.values == [-10, -20, -30, 60])
        try FileManager.default.removeItem(at: file)
        session.saveEntry()
        #expect(session.game?.rounds.count == 1)
        #expect(session.screen == .play)
        #expect(session.error == nil)
    }
}

@Test func rejectsDamagedRoundsWithoutReplacingTheArchive() throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        try book.save(round(), game: id)
        let json = try String(contentsOf: file, encoding: .utf8)
        let broken = json.replacingOccurrences(of: #""first":10"#, with: #""first":-10"#)
        #expect(broken != json)
        try broken.write(to: file, atomically: true, encoding: .utf8)
        #expect(throws: Scorebook.InvalidInput.invalidRound) { try Scorebook(file: file) }
        #expect(try String(contentsOf: file, encoding: .utf8) == broken)
    }
}

@Test func interruptedCorrectionKeepsTheDraftAndTime() throws {
    try withStore { book, file in
        try book.start(names)
        let original = try round()
        try book.save(original, game: #require(book.activeID))
        let session = Session(book: book)
        session.open(book.games[0])
        session.showRounds()
        session.edit(0, round: original)
        session.draft.select(.second)
        session.draft.add(13)
        let start = ContinuousClock.now
        session.clock.toggle(at: start)
        session.clock.pause(at: start + .seconds(7))
        #expect(session.screen == .correct(index: 0))
        #expect(session.draft.selected == .second)
        #expect(session.draft.selectedTiles == [20, 13])
        #expect(try Scorebook(file: file).games[0].totals.values == [-10, -20, -30, 60])
        session.saveEntry()
        #expect(session.screen == .rounds)
        #expect(session.clock.seconds == 53)
        #expect(session.clock.action == "Resume")
        #expect(try Scorebook(file: file).games[0].totals.values == [-10, -33, -30, 73])
    }
}

@Test func recoveryPreservesEachDamagedFile() throws {
    try withStore { book, file in
        try book.start(names)
        let original = try String(contentsOf: file, encoding: .utf8)
        let damaged = original.replacingOccurrences(of: "Ana", with: "  ")
        try damaged.write(to: file, atomically: true, encoding: .utf8)
        #expect(throws: Scorebook.InvalidInput.missingName) { try Scorebook(file: file) }
        let first = try Scorebook.backUpDamagedFile(file)
        let fresh = try Scorebook(file: file)
        #expect(fresh.games.isEmpty)
        try fresh.start(names)
        try Data("bad JSON".utf8).write(to: file)
        let second = try Scorebook.backUpDamagedFile(file)
        #expect(first != second)
        #expect(try String(contentsOf: first, encoding: .utf8) == damaged)
        #expect(try String(contentsOf: second, encoding: .utf8) == "bad JSON")
    }
}

@Test func tabletopControlsContinueThroughReturnToPlay() throws {
    try withStore { book, _ in
        try book.start(names)
        let session = Session(book: book)
        session.open(book.games[0])
        session.durationText = " 75\n"
        session.configure(seconds: try #require(session.enteredDuration))
        session.showRounds()
        session.clock.toggle()
        let tick = session.clock.nextTick
        session.backToGame()
        #expect(session.screen == .play)
        #expect(session.clock.running)
        #expect(session.clock.nextTick == tick)
        #expect(session.clock.seconds == 75)
    }
}
