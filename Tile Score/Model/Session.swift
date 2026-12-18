import Foundation
import Observation

@Observable final class Session {
    enum Screen: Equatable {
        case history, setup, play, rounds, standings
        case score(holding: TurnClock)
        case correct(index: Int)
    }

    let book: Scorebook
    private(set) var screen = Screen.history
    private(set) var gameID: UUID?
    var names = Four { _ in "" }
    var durationText = String(TurnClock.defaultSeconds)
    var clock: TurnClock
    var draft = Draft()
    var error: String?

    init(book: Scorebook) {
        self.book = book
        clock = TurnClock(seconds: book.activeSeconds)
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
        durationText = String(TurnClock.defaultSeconds)
        screen = .setup
    }

    var enteredDuration: Int? {
        guard let seconds = Int(durationText.trimmingCharacters(in: .whitespacesAndNewlines)),
              seconds >= TurnClock.minimumSeconds else { return nil }
        return seconds
    }

    func start() {
        guard let seconds = enteredDuration else { return }
        save {
            try book.start(names, seconds: seconds)
            gameID = book.activeID
            clock = TurnClock(seconds: seconds)
            screen = .play
        }
    }

    func open(_ game: Game) {
        gameID = game.id
        screen = active ? .play : .standings
    }

    func deleteGame(_ id: UUID) {
        save {
            let wasActive = book.activeID == id
            try book.deleteGame(id)
            if wasActive { clock = TurnClock() }
            if gameID == id { history() }
        }
    }

    func deleteRound(at index: Int) {
        guard let gameID else { return }
        save { try book.deleteRound(at: index, game: gameID) }
    }

    func setActive(_ playing: Bool) {
        save {
            try book.activate(playing ? gameID : nil)
            clock = TurnClock(seconds: book.activeSeconds)
            screen = playing ? .play : .standings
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
        let previousActiveID = book.activeID
        let previousGame = game
        let wasActive = active
        do {
            try change()
            error = nil
        } catch is Scorebook.HistoryChanged {
            if previousActiveID != book.activeID {
                clock = TurnClock(seconds: book.activeSeconds)
            }
            error = "History changed in another window. Your change wasn’t saved. Review the update and try again."
            guard previousGame != game || wasActive != active else { return }
            switch screen {
            case .score where active:
                return
            case .correct(let index):
                if let rounds = previousGame?.rounds, rounds.indices.contains(index),
                   rounds[index].id != nil, let newIndex = game?.rounds.firstIndex(of: rounds[index]) {
                    screen = .correct(index: newIndex)
                    return
                }
            default: break
            }
            history()
            draft = Draft()
        } catch {
            self.error = "Couldn’t save changes. " + error.localizedDescription
        }
    }
}
