import Foundation
import Observation

@Observable final class Session {
    enum Screen: Equatable {
        case history, setup, play, duration, rounds, standings
        case score(holding: TurnClock)
        case correct(index: Int)
    }

    let book: Scorebook
    private(set) var screen = Screen.history
    private(set) var gameID: UUID?
    var names = Four { _ in "" }
    var durationText = ""
    var clock: TurnClock
    var draft = Draft()
    var error: String?

    init(book: Scorebook) {
        self.book = book
        clock = TurnClock(seconds: book.seconds)
    }

    var game: Game? { book.games.first { $0.id == gameID } }
    var active: Bool { gameID != nil && gameID == book.activeID }

    func history() {
        clock.pause()
        gameID = nil
        screen = .history
    }

    func setup() {
        names = Four { _ in "" }
        screen = .setup
    }

    func start() {
        save {
            try book.start(names)
            gameID = book.activeID
            clock.reset()
            screen = .play
        }
    }

    func open(_ game: Game) {
        gameID = game.id
        screen = active ? .play : .standings
    }

    func setActive(_ playing: Bool) {
        save {
            try book.activate(playing ? gameID : nil)
            clock.reset()
            screen = playing ? .play : .standings
        }
    }

    func showDuration() {
        clock.pause()
        durationText = String(book.seconds)
        screen = .duration
    }

    var enteredDuration: Int? {
        Int(durationText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func configure(seconds: Int) {
        save {
            try book.configure(seconds: seconds)
            clock = TurnClock(seconds: seconds)
            screen = .play
        }
    }

    func showRounds() {
        clock.pause()
        screen = .rounds
    }

    func backToGame() {
        screen = active ? .play : .standings
    }

    func scoreRound(at now: ContinuousClock.Instant = .now) {
        clock.pause(at: now)
        draft = Draft()
        screen = .score(holding: clock)
    }

    func edit(_ index: Int, round: Round) {
        clock.pause()
        draft = Draft(editing: round)
        screen = .correct(index: index)
    }

    func cancelEntry() {
        if case .score(let previous) = screen {
            clock = previous
            screen = .play
        } else {
            showRounds()
        }
        draft = Draft()
    }

    func saveEntry() {
        guard let gameID, let round = draft.round else { return }
        save {
            switch screen {
            case .score:
                try book.save(round, game: gameID)
                clock.reset()
                screen = .play
            case .correct(let index):
                try book.save(round, game: gameID, replacing: index)
                showRounds()
            default: return
            }
            draft = Draft()
        }
    }

    private func save(_ change: () throws -> Void) {
        do {
            try change()
            error = nil
        } catch {
            self.error = "Couldn’t save changes. " + error.localizedDescription
        }
    }
}
