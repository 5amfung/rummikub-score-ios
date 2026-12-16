import Foundation
import Observation

@Observable final class Scorebook {
    enum InvalidInput: Error { case missingName, missingGame, invalidDuration }

    private struct Archive: Codable {
        var games: [Game] = []
        var activeID: UUID?
        var seconds = 60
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
            guard saved.seconds >= 30 else { throw InvalidInput.invalidDuration }
            archive = saved
        } catch CocoaError.fileReadNoSuchFile {
            archive = Archive()
        }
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
