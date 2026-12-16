import Foundation
import Observation

@Observable final class Scorebook {
    enum InvalidInput: LocalizedError {
        case missingName, missingGame, invalidDuration, invalidRound, invalidArchive

        var errorDescription: String? {
            switch self {
            case .missingName: "Each player needs a name."
            case .missingGame: "This game is missing from history."
            case .invalidDuration: "Enter a turn duration of at least 30 seconds."
            case .invalidRound: "A round has missing or invalid scores."
            case .invalidArchive: "The history contains duplicate games."
            }
        }
    }

    private struct Archive: Codable {
        var games: [Game] = []
        var activeID: UUID?
        var seconds = 60

        func validate() throws {
            guard seconds >= 30 else { throw InvalidInput.invalidDuration }
            let ids = Set(games.map(\.id))
            guard ids.count == games.count else { throw InvalidInput.invalidArchive }
            if let activeID, !ids.contains(activeID) { throw InvalidInput.missingGame }
            for game in games {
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
        }
    }

    private let file: URL
    private var archive: Archive
    var games: [Game] { archive.games }
    var activeID: UUID? { archive.activeID }
    var seconds: Int { archive.seconds }

    init(file: URL) throws {
        self.file = file
        do {
            let saved = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: file))
            try saved.validate()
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

    func start(_ names: Four<String>) throws {
        let trimmed = Four { names[$0].trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !trimmed.values.contains("") else { throw InvalidInput.missingName }
        let game = Game(names: trimmed)
        try commit {
            $0.games.insert(game, at: 0)
            $0.activeID = game.id
        }
    }

    func activate(_ id: UUID?) throws {
        if let id, !games.contains(where: { $0.id == id }) { throw InvalidInput.missingGame }
        try commit { $0.activeID = id }
    }

    func configure(seconds: Int) throws {
        guard seconds >= 30 else { throw InvalidInput.invalidDuration }
        try commit { $0.seconds = seconds }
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
