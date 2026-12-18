import Foundation

enum Seat: Int, CaseIterable, Codable {
    case first, second, third, fourth
}

struct Four<Value> {
    private var first, second, third, fourth: Value

    init(_ first: Value, _ second: Value, _ third: Value, _ fourth: Value) {
        self.first = first
        self.second = second
        self.third = third
        self.fourth = fourth
    }

    init(_ make: (Seat) -> Value) {
        self.init(make(.first), make(.second), make(.third), make(.fourth))
    }

    var values: [Value] { [first, second, third, fourth] }

    subscript(seat: Seat) -> Value {
        get {
            switch seat {
            case .first: first
            case .second: second
            case .third: third
            case .fourth: fourth
            }
        }
        set {
            switch seat {
            case .first: first = newValue
            case .second: second = newValue
            case .third: third = newValue
            case .fourth: fourth = newValue
            }
        }
    }
}

extension Four: Codable where Value: Codable {}
extension Four: Equatable where Value: Equatable {}
extension Four: Sendable where Value: Sendable {}

struct Round: Codable, Equatable {
    var id: UUID?
    let winner: Seat
    let penalties: Four<Int>

    var scores: Four<Int> {
        Four { $0 == winner ? penalties.values.reduce(0, +) : -penalties[$0] }
    }
}

struct Draft {
    var selected: Seat = .first
    private var taps = Four { _ in [Int]() }

    init(editing round: Round? = nil) {
        if let round {
            taps = Four { $0 == round.winner ? [] : [round.penalties[$0]] }
        }
    }

    mutating func add(_ value: Int) {
        guard value > 0 else { return }
        taps[selected].append(value)
    }

    mutating func backspace() { _ = taps[selected].popLast() }
    mutating func clear() { taps[selected].removeAll() }
    var selectedTiles: [Int] { taps[selected] }
    var canUndo: Bool { !taps[selected].isEmpty }

    var winner: Seat? {
        let empty = Seat.allCases.filter { taps[$0].isEmpty }
        return empty.count == 1 ? empty.first : nil
    }

    var scores: Four<Int> {
        round?.scores ?? Four { -taps[$0].reduce(0, +) }
    }

    var round: Round? {
        guard let winner else { return nil }
        return Round(winner: winner, penalties: Four { taps[$0].reduce(0, +) })
    }
}

enum Medal: Int {
    case gold, silver, bronze
}

struct Standing {
    let seat: Seat
    let total: Int
    let medal: Medal?
}

struct Game: Identifiable, Codable, Equatable {
    var id = UUID()
    var created = Date()
    let names: Four<String>
    var seconds: Int?
    var rounds: [Round] = []

    var totals: Four<Int> {
        rounds.reduce(into: Four { _ in 0 }) { totals, round in
            let scores = round.scores
            for seat in Seat.allCases { totals[seat] += scores[seat] }
        }
    }

    var standings: [Standing] {
        let totals = totals
        let positives = Set(totals.values.filter { $0 > 0 }).sorted(by: >)
        return Seat.allCases.sorted { totals[$0] > totals[$1] }.map { seat in
            let score = totals[seat]
            let medal = positives.firstIndex(of: score).flatMap(Medal.init(rawValue:))
            return Standing(seat: seat, total: score, medal: medal)
        }
    }
}
