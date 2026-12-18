import Foundation
import Testing
@testable import Scorekeeper

private let names = Four("Ana", "Bo", "Cy", "Dee")

private func round(wonBy winner: Seat = .fourth, penalties: [Int] = [10, 20, 30]) throws -> Round {
    var draft = Draft()
    for (seat, value) in zip(Seat.allCases.filter { $0 != winner }, penalties) {
        draft.selected = seat
        draft.add(value)
    }
    return try #require(draft.round)
}

@Test func penaltiesCanBeEnteredInAnyOrder() {
    var draft = Draft()
    #expect(draft.selected == .first)
    #expect(draft.round == nil)
    #expect(draft.scores.values == [0, 0, 0, 0])
    draft.selected = .third
    draft.add(1)
    draft.add(2)
    #expect(draft.scores.values == [0, 0, -3, 0])
    #expect(draft.round == nil)
    draft.selected = .first
    draft.add(100)
    draft.add(100)
    draft.backspace()
    #expect(draft.scores.values == [-100, 0, -3, 0])
    #expect(draft.round == nil)
    draft.selected = .fourth
    draft.add(30)
    #expect(draft.winner == .second)
    #expect(draft.round?.scores.values == [-100, 133, -3, -30])
    draft.selected = .third
    draft.backspace()
    #expect(draft.scores.values == [-100, 131, -1, -30])
    draft.backspace()
    #expect(draft.scores.values == [-100, 0, 0, -30])
    #expect(draft.round == nil)
}

@Test func enteringTheFourthPenaltyAndClearingAnotherChangesTheWinner() {
    var draft = Draft()
    draft.add(10)
    draft.selected = .second
    draft.add(20)
    draft.selected = .third
    draft.add(30)
    draft.selected = .fourth
    #expect(draft.scores[.fourth] == 60)
    #expect(!draft.canUndo)
    draft.add(8)
    #expect(draft.winner == nil)
    #expect(draft.round == nil)
    #expect(draft.scores.values == [-10, -20, -30, -8])
    draft.backspace()
    #expect(draft.round?.scores.values == [-10, -20, -30, 60])
    draft.add(13)
    draft.selected = .second
    draft.clear()
    #expect(draft.winner == .second)
    #expect(draft.round?.scores.values == [-10, 53, -30, -13])
}

private func withStore(_ verify: (Scorebook, URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appending(path: "games.json")
    try verify(Scorebook(file: url), url)
}

@Test func correctWinnerInSavedArchive() throws {
    try withStore { _, file in
        let archive = """
        {"games":[{"id":"23438125-37C7-43A0-85B4-715534CA8505","created":0,
        "names":{"first":"Ana","second":"Bo","third":"Cy","fourth":"Dee"},
        "rounds":[{"winner":0,"penalties":{"first":0,"second":20,"third":30,"fourth":10}}]}],"seconds":60}
        """
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try archive.write(to: file, atomically: true, encoding: .utf8)
        let session = Session(book: try Scorebook(file: file))
        let game = try #require(session.book.games.first)
        session.open(game)
        session.showRounds()
        session.edit(0, round: try #require(game.rounds.first))
        #expect(session.draft.scores.values == [60, -20, -30, -10])
        session.draft.selected = .first
        session.draft.add(9)
        session.saveEntry()
        #expect(session.screen == .correct(index: 0))
        #expect(session.draft.scores.values == [-9, -20, -30, -10])
        #expect(try Scorebook(file: file).games[0].totals.values == [60, -20, -30, -10])
        session.draft.selected = .third
        session.draft.backspace()
        session.saveEntry()
        let saved = try Scorebook(file: file).games[0]
        #expect(saved.rounds.count == 1)
        #expect(saved.rounds[0].winner == .third)
        #expect(saved.totals.values == [-9, -20, 39, -10])
    }
}

@Test func resumeAndCorrectBeyondTwentyRounds() throws {
    try withStore { book, file in
        try book.start(names)
        let first = try #require(book.activeID)
        for _ in 1...20 { try book.save(round(), game: first) }
        var correction = Draft(editing: book.games[0].rounds[1])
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

@Test func deletingGamesOnlyResetsTheDeletedGamesTurn() throws {
    try withStore { book, file in
        try book.start(names)
        let finished = try #require(book.activeID)
        try book.save(round(), game: finished)
        try book.start(names, seconds: 91)
        let active = try #require(book.activeID)
        let session = Session(book: book)
        let start = ContinuousClock.now
        session.clock.toggle(at: start)
        session.clock.pause(at: start + .seconds(11))

        session.deleteGame(finished)
        let restored = try Scorebook(file: file)
        #expect(restored.games.map(\.id) == [active])
        #expect(restored.activeID == active)
        #expect(session.clock.seconds == 80)
        #expect(session.clock.action == "Resume")

        session.deleteGame(active)
        #expect(session.clock == TurnClock())
        #expect(session.screen == .history)
        let empty = try Scorebook(file: file)
        #expect(empty.games.isEmpty)
        #expect(empty.activeID == nil)
    }
}

@Test func deletingRoundsKeepsTheirOrderAndUpdatesStandings() throws {
    try withStore { book, file in
        try book.start(names)
        let game = try #require(book.activeID)
        for winner in [Seat.first, .second, .fourth] {
            try book.save(round(wonBy: winner), game: game)
        }
        let session = Session(book: book)
        session.open(book.games[0])
        session.showRounds()
        session.deleteRound(at: 1)
        #expect(session.screen == .rounds)
        #expect(session.game?.totals.values == [50, -30, -50, 30])
        let saved = try Scorebook(file: file).games[0]
        #expect(saved.rounds.map(\.winner) == [.first, .fourth])
        #expect(saved.standings.map(\.seat) == [.first, .fourth, .second, .third])

        session.deleteRound(at: 0)
        session.deleteRound(at: 0)
        let restored = try Scorebook(file: file)
        #expect(restored.activeID == game)
        #expect(restored.games[0].rounds.isEmpty)
        #expect(restored.games[0].totals.values == [0, 0, 0, 0])
    }
}

@Test func savingFromAnotherWindowCannotBringBackADeletedGame() throws {
    try withStore { book, file in
        try book.start(names)
        let game = try #require(book.games.first)
        let other = Session(book: try Scorebook(file: file))
        other.open(game)
        other.scoreRound()
        other.draft = Draft(editing: try round())

        try book.deleteGame(game.id)
        other.saveEntry()

        #expect(other.error != nil)
        #expect(other.screen == .history)
        #expect(other.book.games.isEmpty)
        let restored = try Scorebook(file: file)
        #expect(restored.games.isEmpty)
        #expect(restored.activeID == nil)
    }
}

@Test func staleRoundDeletionReloadsHistoryBeforeRetrying() throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        for winner in [Seat.first, .second, .third] {
            try book.save(round(wonBy: winner), game: id)
        }
        let other = Session(book: try Scorebook(file: file))
        other.open(book.games[0])
        other.showRounds()

        try book.deleteRound(at: 0, game: id)
        other.deleteRound(at: 1)
        #expect(other.error != nil)
        #expect(other.screen == .history)
        #expect(other.book.games[0].rounds.map(\.winner) == [.second, .third])
        #expect(try Scorebook(file: file).games[0].rounds.map(\.winner) == [.second, .third])

        other.open(other.book.games[0])
        other.showRounds()
        other.deleteRound(at: 0)
        #expect(other.error == nil)
        #expect(try Scorebook(file: file).games[0].rounds.map(\.winner) == [.third])
    }
}

@Test func staleConfirmationCannotDeleteANewRoundWithIdenticalScores() throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        let scores = try round()
        try book.save(scores, game: id)
        let other = Session(book: try Scorebook(file: file))
        other.open(book.games[0])
        other.showRounds()

        try book.deleteRound(at: 0, game: id)
        try book.save(scores, game: id)
        other.deleteRound(at: 0)
        #expect(other.error != nil)
        #expect(other.screen == .history)
        #expect(try Scorebook(file: file).games[0].rounds.count == 1)
    }
}

@Test func unrelatedDeletionPreservesTheDraftAndPausedTurnOnConflict() throws {
    try withStore { book, file in
        try book.start(names)
        let old = try #require(book.activeID)
        try book.start(names)
        let active = try #require(book.activeID)
        try book.save(round(), game: active)
        let other = Session(book: try Scorebook(file: file))
        other.open(book.games[0])
        let start = ContinuousClock.now
        other.clock.toggle(at: start)
        other.clock.pause(at: start + .seconds(7))
        other.showRounds()
        other.edit(0, round: book.games[0].rounds[0])
        other.draft.selected = .second
        other.draft.add(13)

        try book.deleteGame(old)
        other.saveEntry()
        #expect(other.error != nil)
        #expect(other.screen == .correct(index: 0))
        #expect(other.clock.seconds == 53)
        #expect(other.draft.selectedTiles == [20, 13])

        other.saveEntry()
        #expect(other.error == nil)
        let restored = try Scorebook(file: file)
        #expect(restored.games.map(\.id) == [active])
        #expect(restored.games[0].rounds[0].penalties[.second] == 33)
    }
}

@Test(arguments: [0, 2])
func deletingAnotherRoundPreservesTheCorrection(at deletedIndex: Int) throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        for _ in 0..<3 { try book.save(round(), game: id) }
        let other = Session(book: try Scorebook(file: file))
        let original = book.games[0].rounds[1]
        other.open(book.games[0])
        other.showRounds()
        other.edit(1, round: original)
        other.draft.selected = .second
        other.draft.add(13)

        try book.deleteRound(at: deletedIndex, game: id)
        other.saveEntry()
        let updatedIndex = deletedIndex == 0 ? 0 : 1
        #expect(other.error != nil)
        #expect(other.screen == .correct(index: updatedIndex))
        #expect(other.draft.selectedTiles == [20, 13])
        other.saveEntry()
        #expect(other.error == nil)
        let remaining = try Scorebook(file: file).games[0].rounds
        #expect(remaining.count == 2)
        #expect(remaining[updatedIndex].id == original.id)
        #expect(remaining[updatedIndex].penalties[.second] == 33)
        #expect(remaining[1 - updatedIndex].penalties[.second] == 20)
    }
}

@Test func conflictingLegacyCorrectionCannotOverwriteAMatchingRound() throws {
    try withStore { _, file in
        let archive = """
        {"games":[{"id":"23438125-37C7-43A0-85B4-715534CA8505","created":0,
        "names":{"first":"Ana","second":"Bo","third":"Cy","fourth":"Dee"},"rounds":[
        {"winner":0,"penalties":{"first":0,"second":20,"third":30,"fourth":10}},
        {"winner":0,"penalties":{"first":0,"second":25,"third":30,"fourth":10}}]}],"seconds":60}
        """
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try archive.write(to: file, atomically: true, encoding: .utf8)
        let session = Session(book: try Scorebook(file: file))
        let game = session.book.games[0]
        session.open(game)
        session.showRounds()
        session.edit(1, round: game.rounds[1])
        session.draft.selected = .second
        session.draft.add(13)

        try Scorebook(file: file).save(game.rounds[1], game: game.id, replacing: 0)
        session.saveEntry()
        #expect(session.error != nil)
        #expect(session.screen == .history)
        session.saveEntry()
        let saved = try Scorebook(file: file)
        #expect(saved.games[0].rounds.map { $0.penalties[.second] } == [25, 25])
    }
}

@Test func deletingAPreviousRoundPreservesNewScoreEntry() throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        try book.save(round(), game: id)
        let other = Session(book: try Scorebook(file: file))
        other.open(book.games[0])
        other.scoreRound()
        let entry = other.screen
        other.draft = Draft(editing: try round(wonBy: .second))

        try book.deleteRound(at: 0, game: id)
        other.saveEntry()
        #expect(other.error != nil)
        #expect(other.screen == entry)
        #expect(other.draft.winner == .second)
        other.saveEntry()
        #expect(try Scorebook(file: file).games[0].rounds.map(\.winner) == [.second])
    }
}

@Test func reformattingHistoryDoesNotBlockDeletion() throws {
    try withStore { book, file in
        try book.start(names)
        let id = try #require(book.activeID)
        try book.save(round(), game: id)
        var data = try Data(contentsOf: file)
        data.append(0x0A)
        try data.write(to: file)

        try book.deleteRound(at: 0, game: id)
        #expect(try Scorebook(file: file).games[0].rounds.isEmpty)
    }
}

@Test func invalidDeletionsLeaveHistoryIntact() throws {
    try withStore { book, file in
        try book.start(names)
        let game = try #require(book.activeID)
        try book.save(round(), game: game)
        let original = try Data(contentsOf: file)
        #expect(throws: Scorebook.InvalidInput.missingGame) { try book.deleteGame(UUID()) }
        #expect(throws: Scorebook.InvalidInput.missingGame) { try book.deleteRound(at: 0, game: UUID()) }
        for index in [-1, 1] {
            #expect(throws: Scorebook.InvalidInput.invalidRound) { try book.deleteRound(at: index, game: game) }
        }
        #expect(try Data(contentsOf: file) == original)
    }
}

@Test func failedDeletionsPreserveTheGameAndPausedTurn() throws {
    try withStore { book, file in
        try book.start(names, seconds: 91)
        let game = try #require(book.activeID)
        try book.save(round(), game: game)
        let session = Session(book: book)
        session.open(book.games[0])
        let start = ContinuousClock.now
        session.clock.toggle(at: start)
        session.clock.pause(at: start + .seconds(11))
        session.showRounds()
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)

        session.deleteRound(at: 0)
        #expect(session.error != nil)
        #expect(session.game?.rounds.count == 1)
        #expect(session.screen == .rounds)
        session.error = nil
        session.history()
        session.deleteGame(game)
        #expect(session.error != nil)
        #expect(book.games.map(\.id) == [game])
        #expect(book.activeID == game)
        #expect(session.clock.seconds == 80)
        #expect(session.clock.action == "Resume")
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
        let session = Session(book: book)
        session.setup()
        session.names = names
        session.durationText = "91"
        session.start()
        #expect(session.error != nil)
        #expect(session.screen == .setup)
        #expect(session.durationText == "91")
        #expect(book.games.count == 1)
        #expect(book.activeID == id)
        #expect(session.clock.duration == 60)
        #expect(throws: (any Error).self) { try book.activate(nil) }
        #expect(book.activeID == id)
        try FileManager.default.removeItem(at: file)
        try Data("broken".utf8).write(to: file)
        #expect(throws: DecodingError.self) { try Scorebook(file: file) }
    }
}

@Test func newGameDefaultsToOneMinuteAndEachGameKeepsItsDuration() throws {
    try withStore { book, file in
        let session = Session(book: book)
        session.setup()
        session.names = names
        session.durationText = " 91\n"
        session.start()
        #expect(session.clock.seconds == 91)
        session.history()
        session.setup()
        #expect(session.durationText == "60")
        session.names = names
        session.start()
        #expect(session.clock.seconds == 60)

        let restored = Session(book: try Scorebook(file: file))
        #expect(restored.book.games.map(\.seconds) == [60, 91])
        restored.open(restored.book.games[1])
        restored.setActive(true)
        #expect(restored.clock.seconds == 91)
        let reopened = Session(book: try Scorebook(file: file))
        reopened.open(reopened.book.games[1])
        #expect(reopened.screen == .play)
        #expect(reopened.clock.seconds == 91)
    }
}

@Test func legacyGamesKeepTheirSharedDurationAfterStartingANewGame() throws {
    try withStore { _, file in
        let archive = """
        {"games":[{"id":"23438125-37C7-43A0-85B4-715534CA8505","created":0,
        "names":{"first":"Ana","second":"Bo","third":"Cy","fourth":"Dee"},"rounds":[]}],
        "activeID":"23438125-37C7-43A0-85B4-715534CA8505","seconds":85}
        """
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try archive.write(to: file, atomically: true, encoding: .utf8)
        let session = Session(book: try Scorebook(file: file))
        session.open(session.book.games[0])
        #expect(session.clock.seconds == 85)
        session.history()
        session.setup()
        #expect(session.durationText == "60")
        session.names = names
        session.start()
        #expect(try Scorebook(file: file).games.map(\.seconds) == [60, 85])
    }
}

@Test func invalidDurationLeavesCurrentGameUntouched() throws {
    try withStore { book, file in
        try book.start(names, seconds: 75)
        let active = book.activeID
        let session = Session(book: book)
        session.setup()
        session.names = names
        for input in ["", "29", "-30", "30.5", "one minute", "\(Int.max)0"] {
            session.durationText = input
            #expect(session.enteredDuration == nil)
            session.start()
            #expect(session.screen == .setup)
        }
        #expect(throws: Scorebook.InvalidInput.invalidDuration) { try book.start(names, seconds: 29) }
        #expect(try Scorebook(file: file).activeID == active)
        session.durationText = "30"
        session.start()
        #expect(session.clock.duration == 30)
        #expect(try Scorebook(file: file).games.count == 2)
    }
}

@Test func browsingHistoryPreservesTheActiveGamesPausedTurn() throws {
    try withStore { book, _ in
        try book.start(names, seconds: 30)
        try book.start(names, seconds: 91)
        let session = Session(book: book)
        session.open(book.games[0])
        let start = ContinuousClock.now
        session.clock.toggle(at: start)
        session.clock.pause(at: start + .seconds(11))
        session.history()
        session.open(book.games[1])
        session.showRounds()
        session.backToGame()
        session.history()
        session.open(book.games[0])
        #expect(session.screen == .play)
        #expect(session.clock.action == "Resume")
        #expect(session.clock.seconds == 80)
        session.clock.reset()
        #expect(session.clock.seconds == 91)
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
        #expect(session.draft.selected == .first)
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
        session.draft.selected = .second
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

@Test func roundHistoryKeepsTheTurnPausedUntilResumed() throws {
    try withStore { book, _ in
        try book.start(names, seconds: 75)
        let session = Session(book: book)
        session.open(book.games[0])
        session.clock.toggle(at: .now - .milliseconds(12_250))
        session.showRounds()
        #expect(session.screen == .rounds)
        #expect(session.clock.status == "Paused")
        #expect(session.clock.seconds == 63)

        session.backToGame()
        #expect(session.screen == .play)
        #expect(session.clock.action == "Resume")
        #expect(session.clock.seconds == 63)

        let resume = ContinuousClock.now + .seconds(90)
        session.clock.toggle(at: resume)
        #expect(session.clock.running)
        _ = session.clock.tick(at: resume + .milliseconds(750))
        #expect(session.clock.seconds == 62)
    }
}
