import Foundation
import Observation

@Observable final class Scorebook {
    struct HistoryChanged: Error {}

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

    private struct Archive: Codable, Equatable {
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
    private var savedData: Data?
    private var archive: Archive
    var games: [Game] { archive.games }
    var activeID: UUID? { archive.activeID }
    var activeSeconds: Int { games.first { $0.id == activeID }?.seconds ?? TurnClock.defaultSeconds }

    init(file: URL) throws {
        self.file = file
        let data = try Self.read(file)
        savedData = data
        if let data {
            archive = try Self.decode(data)
        } else {
            archive = Archive()
        }
    }

    private static func read(_ file: URL) throws -> Data? {
        do {
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    private static func decode(_ data: Data) throws -> Archive {
        var saved = try JSONDecoder().decode(Archive.self, from: data)
        try saved.restore()
        return saved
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

    func deleteGame(_ id: UUID) throws {
        guard let index = games.firstIndex(where: { $0.id == id }) else { throw InvalidInput.missingGame }
        try commit {
            $0.games.remove(at: index)
            if $0.activeID == id { $0.activeID = nil }
        }
    }

    func deleteRound(at index: Int, game id: UUID) throws {
        guard let game = games.firstIndex(where: { $0.id == id }) else { throw InvalidInput.missingGame }
        guard games[game].rounds.indices.contains(index) else { throw InvalidInput.invalidRound }
        try commit { $0.games[game].rounds.remove(at: index) }
    }

    func save(_ round: Round, game id: UUID, replacing index: Int? = nil) throws {
        guard let game = games.firstIndex(where: { $0.id == id }) else { throw InvalidInput.missingGame }
        if let index, !games[game].rounds.indices.contains(index) { throw InvalidInput.invalidRound }
        try commit {
            var saved = round
            if let index {
                saved.id = $0.games[game].rounds[index].id
                $0.games[game].rounds[index] = saved
            } else {
                saved.id = UUID()
                $0.games[game].rounds.append(saved)
            }
        }
    }

    private func commit(_ edit: (inout Archive) -> Void) throws {
        if let current = try Self.read(file), current != savedData {
            let updated = try Self.decode(current)
            savedData = current
            if updated != archive {
                archive = updated
                throw HistoryChanged()
            }
        }
        var next = archive
        edit(&next)
        let data = try JSONEncoder().encode(next)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        savedData = data
        archive = next
    }
}
