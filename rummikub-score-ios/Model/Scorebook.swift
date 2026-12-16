import Foundation
import Observation

@Observable final class Scorebook {
    enum InvalidInput: LocalizedError {
        case missingName, missingGame, invalidDuration, invalidRound, invalidArchive

        var errorDescription: String? {
            switch self {
            case .missingName: "Each player needs a name."
            case .missingGame: "This game is missing from history."
            case .invalidDuration: "Enter \(TurnClock.minimumSeconds) or more whole seconds."
            case .invalidRound: "A round has missing or invalid scores."
            case .invalidArchive: "The history contains duplicate games."
            }
        }
    }

    private struct Archive: Codable {
        var games: [Game] = []
        var activeID: UUID?
        var seconds: Int?

        mutating func restore() throws {
            let ids = Set(games.map(\.id))
            guard ids.count == games.count else { throw InvalidInput.invalidArchive }
            if let activeID, !ids.contains(activeID) { throw InvalidInput.missingGame }
            for index in games.indices {
                let game = games[index]
                guard let duration = game.seconds ?? seconds, duration >= TurnClock.minimumSeconds else {
                    throw InvalidInput.invalidDuration
                }
                games[index].seconds = duration
                guard !game.names.values.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { throw InvalidInput.missingName }
                var awarded = 0
                for round in game.rounds {
                    for seat in Seat.allCases {
                        let penalty = round.penalties[seat]
                        guard seat == round.winner ? penalty == 0 : penalty > 0,
                              penalty <= Int.max - awarded else { throw InvalidInput.invalidRound }
                        awarded += penalty
                    }
                }
            }
            seconds = nil
        }
    }

    private let file: URL
    private var archive: Archive
    var games: [Game] { archive.games }
    var activeID: UUID? { archive.activeID }
    var activeSeconds: Int { games.first { $0.id == activeID }?.seconds ?? TurnClock.defaultSeconds }

    init(file: URL) throws {
        self.file = file
        do {
            var saved = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: file))
            try saved.restore()
            archive = saved
        } catch CocoaError.fileReadNoSuchFile {
            archive = Archive()
        }
    }

    static func backUpDamagedFile(_ file: URL) throws -> URL {
        let backup = file.deletingLastPathComponent().appending(path: "games-backup-\(UUID()).json")
        try FileManager.default.moveItem(at: file, to: backup)
        return backup
    }

    func start(_ names: Four<String>, seconds: Int = TurnClock.defaultSeconds) throws {
        guard seconds >= TurnClock.minimumSeconds else { throw InvalidInput.invalidDuration }
        let trimmed = Four { names[$0].trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !trimmed.values.contains("") else { throw InvalidInput.missingName }
        let game = Game(names: trimmed, seconds: seconds)
        try commit {
            $0.games.insert(game, at: 0)
            $0.activeID = game.id
        }
    }

    func activate(_ id: UUID?) throws {
        if let id, !games.contains(where: { $0.id == id }) { throw InvalidInput.missingGame }
        try commit { $0.activeID = id }
    }

    func save(_ round: Round, game id: UUID, replacing index: Int? = nil) throws {
        guard let game = games.firstIndex(where: { $0.id == id }) else { throw InvalidInput.missingGame }
        if let index, !games[game].rounds.indices.contains(index) { throw InvalidInput.invalidRound }
        try commit {
            if let index {
                $0.games[game].rounds[index] = round
            } else {
                $0.games[game].rounds.append(round)
            }
        }
    }

    private func commit(_ edit: (inout Archive) -> Void) throws {
        var next = archive
        edit(&next)
        let data = try JSONEncoder().encode(next)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        archive = next
    }
}
